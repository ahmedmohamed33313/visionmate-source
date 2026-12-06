class User {
  final int id;
  final String email;
  final String fullName;
  final String phone;

  const User({required this.id, required this.email, this.fullName = '', this.phone = ''});

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as int,
        email: json['email'] as String? ?? '',
        fullName: json['full_name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
      );
}

class AuthResult {
  final User user;
  final String access;
  final String refresh;

  const AuthResult({required this.user, required this.access, required this.refresh});

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final tokens = json['tokens'] as Map<String, dynamic>?;
    final access = (json['access'] ?? tokens?['access']) as String;
    final refresh = (json['refresh'] ?? tokens?['refresh']) as String;
    return AuthResult(
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      access: access,
      refresh: refresh,
    );
  }
}

class UserSettings {
  final String language;
  final String detailLevel;
  final double speechRate;
  final bool autoSpeakResults;
  final bool announceScreens;
  final bool highContrast;
  final bool largeText;
  final bool saveImages;

  const UserSettings({
    this.language = 'ar',
    this.detailLevel = 'detailed',
    this.speechRate = 0.5,
    this.autoSpeakResults = true,
    this.announceScreens = true,
    this.highContrast = false,
    this.largeText = true,
    this.saveImages = true,
  });

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
        language: json['language'] as String? ?? 'ar',
        detailLevel: json['detail_level'] as String? ?? 'detailed',
        speechRate: (json['speech_rate'] as num?)?.toDouble() ?? 0.5,
        autoSpeakResults: json['auto_speak_results'] as bool? ?? true,
        announceScreens: json['announce_screens'] as bool? ?? true,
        highContrast: json['high_contrast'] as bool? ?? false,
        largeText: json['large_text'] as bool? ?? true,
        saveImages: json['save_images'] as bool? ?? true,
      );

  UserSettings copyWith({
    String? language,
    String? detailLevel,
    double? speechRate,
    bool? autoSpeakResults,
    bool? announceScreens,
    bool? highContrast,
    bool? largeText,
    bool? saveImages,
  }) =>
      UserSettings(
        language: language ?? this.language,
        detailLevel: detailLevel ?? this.detailLevel,
        speechRate: speechRate ?? this.speechRate,
        autoSpeakResults: autoSpeakResults ?? this.autoSpeakResults,
        announceScreens: announceScreens ?? this.announceScreens,
        highContrast: highContrast ?? this.highContrast,
        largeText: largeText ?? this.largeText,
        saveImages: saveImages ?? this.saveImages,
      );

  Map<String, dynamic> toJson() => {
        'language': language,
        'detail_level': detailLevel,
        'speech_rate': speechRate,
        'auto_speak_results': autoSpeakResults,
        'announce_screens': announceScreens,
        'high_contrast': highContrast,
        'large_text': largeText,
        'save_images': saveImages,
      };
}

class EmergencyContact {
  final String name;
  final String phone;
  final String relationship;
  final bool notifyOnFailure;
  final String notes;

  const EmergencyContact({
    this.name = '',
    this.phone = '',
    this.relationship = '',
    this.notifyOnFailure = false,
    this.notes = '',
  });

  factory EmergencyContact.fromJson(Map<String, dynamic> json) => EmergencyContact(
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        relationship: json['relationship'] as String? ?? '',
        notifyOnFailure: json['notify_on_failure'] as bool? ?? false,
        notes: json['notes'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'relationship': relationship,
        'notify_on_failure': notifyOnFailure,
        'notes': notes,
      };

  bool get isEmpty => name.isEmpty && phone.isEmpty;
}

class AnalysisSummary {
  final int id;
  final String status;
  final String question;
  final String preview;
  final DateTime createdAt;
  final bool hasImage;

  const AnalysisSummary({
    required this.id,
    required this.status,
    required this.question,
    required this.preview,
    required this.createdAt,
    required this.hasImage,
  });

  factory AnalysisSummary.fromJson(Map<String, dynamic> json) => AnalysisSummary(
        id: json['id'] as int,
        status: json['status'] as String? ?? 'success',
        question: json['question'] as String? ?? '',
        preview: json['preview'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        hasImage: json['has_image'] as bool? ?? false,
      );
}

class Analysis {
  final int id;
  final String status;
  final String question;
  final String language;
  final String description;
  final String provider;
  final String model;
  final int latencyMs;
  final bool hasImage;
  final String errorCode;
  final String errorMessage;
  final DateTime createdAt;

  const Analysis({
    required this.id,
    required this.status,
    this.question = '',
    this.language = 'ar',
    this.description = '',
    this.provider = '',
    this.model = '',
    this.latencyMs = 0,
    this.hasImage = false,
    this.errorCode = '',
    this.errorMessage = '',
    required this.createdAt,
  });

  factory Analysis.fromJson(Map<String, dynamic> json) => Analysis(
        id: json['id'] as int,
        status: json['status'] as String? ?? 'success',
        question: json['question'] as String? ?? '',
        language: json['language'] as String? ?? 'ar',
        description: json['description'] as String? ?? '',
        provider: json['provider'] as String? ?? '',
        model: json['model'] as String? ?? '',
        latencyMs: json['latency_ms'] as int? ?? 0,
        hasImage: json['has_image'] as bool? ?? false,
        errorCode: json['error_code'] as String? ?? '',
        errorMessage: json['error_message'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
      );
}

/// One guess from the single-letter recognizer (top-3 list).
class LetterGuess {
  final String letter;
  final String nameAr;
  final String nameEn;
  final double probability;

  const LetterGuess({
    required this.letter,
    this.nameAr = '',
    this.nameEn = '',
    this.probability = 0,
  });

  factory LetterGuess.fromJson(Map<String, dynamic> json) => LetterGuess(
        letter: json['letter'] as String? ?? '',
        nameAr: json['name_ar'] as String? ?? '',
        nameEn: json['name_en'] as String? ?? '',
        probability: (json['probability'] as num?)?.toDouble() ?? 0,
      );
}

/// Result of POST /api/vision/letter/: one handwritten letter read by a small
/// CNN on the server (not by the scene-description model).
class LetterResult {
  final String letter;
  final String nameAr;
  final String nameEn;
  final double confidence;
  final List<LetterGuess> top3;
  final String speak;
  final String model;
  final int latencyMs;

  /// How many dots were merged into the letter (Arabic letters differ by dots).
  final int mergedDots;

  const LetterResult({
    required this.letter,
    this.nameAr = '',
    this.nameEn = '',
    this.confidence = 0,
    this.top3 = const <LetterGuess>[],
    this.speak = '',
    this.model = '',
    this.latencyMs = 0,
    this.mergedDots = 0,
  });

  factory LetterResult.fromJson(Map<String, dynamic> json) => LetterResult(
        letter: json['letter'] as String? ?? '',
        nameAr: json['name_ar'] as String? ?? '',
        nameEn: json['name_en'] as String? ?? '',
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
        top3: ((json['top3'] as List<dynamic>?) ?? const <dynamic>[])
            .map((e) => LetterGuess.fromJson(e as Map<String, dynamic>))
            .toList(),
        speak: json['speak'] as String? ?? '',
        model: json['model'] as String? ?? '',
        latencyMs: json['latency_ms'] as int? ?? 0,
        mergedDots:
            ((json['pipeline'] as Map<String, dynamic>?)?['merged_dots'] as int?) ?? 0,
      );

  /// What to say out loud. Below 70% the letter is said with a hedge, because
  /// the model is not sure and the user must not be told a guess as a fact.
  String spokenText({bool english = false}) {
    if (confidence >= 0.7) {
      return english ? 'The letter is $nameEn' : 'الحرف $nameAr';
    }
    return english
        ? 'It looks like $nameEn, but I am not sure'
        : 'أظن الحرف $nameAr، بس مش متأكد';
  }
}

class ApiException implements Exception {
  final String code;
  final String message;
  final bool retryable;

  /// Per-field messages from the backend's `details` (validation errors only).
  final Map<String, List<String>> fields;

  const ApiException(this.code, this.message, {this.retryable = false, this.fields = const {}});

  @override
  String toString() => 'ApiException($code): $message';

  static String _field(String key, bool ar) {
    const names = {
      'email': ['البريد الإلكتروني', 'Email'],
      'password': ['كلمة المرور', 'Password'],
      'password_confirm': ['تأكيد كلمة المرور', 'Password confirmation'],
      'full_name': ['الاسم', 'Name'],
      'phone': ['رقم الموبايل', 'Phone'],
    };
    final n = names[key];
    return n == null ? key : (ar ? n[0] : n[1]);
  }

  /// Known Django messages in Egyptian Arabic. Unknown ones are shown as sent.
  static String _msg(String m, bool ar) {
    if (!ar) return m;
    final l = m.toLowerCase();
    if (l.contains('too common')) return 'كلمة المرور دي شائعة أوي. اختار كلمة أصعب.';
    if (l.contains('entirely numeric')) return 'كلمة المرور مينفعش تبقى أرقام بس.';
    if (l.contains('too short')) return 'كلمة المرور قصيرة. لازم ٦ حروف على الأقل.';
    if (l.contains('no more than')) return 'النص طويل أوي. اختصره.';
    if (l.contains('too similar')) return 'كلمة المرور شبه بياناتك (الاسم أو الإيميل). غيّرها.';
    if (l.contains('already exists')) return 'الإيميل ده متسجل قبل كده. جرب تسجل دخول.';
    if (l.contains('do not match')) return 'كلمتين المرور مش زي بعض.';
    if (l.contains('valid email')) return 'اكتب بريد إلكتروني صحيح.';
    if (l.contains('may not be blank') || l.contains('required')) return 'الخانة دي مطلوبة.';
    return m;
  }

  List<String> _validationLines(bool ar) {
    final out = <String>[];
    fields.forEach((key, list) {
      for (final m in list) {
        out.add('${_field(key, ar)}: ${_msg(m, ar)}');
      }
    });
    return out;
  }

  /// Turn any backend error code into a sentence the app can speak.
  String spokenFor(String language) {
    final ar = language == 'ar';
    switch (code) {
      case 'not_authenticated':
      case 'permission_denied':
        return ar ? 'انتهت الجلسة. سجل الدخول من جديد.' : 'Your session ended. Please sign in again.';
      case 'ai_timeout':
        return ar ? 'الوصف اتأخر. جرب تاني.' : 'The description took too long. Try again.';
      case 'ai_unavailable':
      case 'ai_rate_limited':
        return ar
            ? 'خدمة الوصف مش متاحة دلوقتي. جرب بعد شوية.'
            : 'The description service is unavailable right now. Try again shortly.';
      case 'ai_unauthorized':
        return ar
            ? 'مفتاح خدمة الذكاء الاصطناعي مرفوض. راجع إعدادات السيرفر.'
            : 'The AI service rejected its key. Check the server settings.';
      case 'image_too_large':
        return ar ? 'الصورة كبيرة أوي. خليها أصغر من ٨ ميجا.' : 'That image is too large. Keep it under 8 MB.';
      case 'unsupported_image_type':
        return ar ? 'الصيغة دي مش مدعومة. استخدم صورة JPG أو PNG.' : 'That format is not supported. Use JPG or PNG.';
      case 'invalid_image':
        return ar ? 'الملف ده مش صورة سليمة.' : 'That file is not a valid image.';
      case 'throttled':
        return ar ? 'طلبات كتير. استنى دقيقة وجرب.' : 'Too many requests. Wait a minute and try again.';
      case 'offline':
        return ar ? 'مفيش اتصال بالإنترنت.' : 'No internet connection.';
      case 'server_unreachable':
        final base = ar
            ? 'مش قادر أوصل للسيرفر. الإنترنت شغال، بس السيرفر مش بيرد. راجع عنوان السيرفر أو جرب بعد شوية.'
            : 'Cannot reach the server. Your internet works, but the server is not answering. Check the server address or try again shortly.';
        // The technical reason (error type and server address) helps find the real cause.
        return message.isEmpty ? base : '$base\n[$message]';
      case 'validation_error':
        final lines = _validationLines(ar);
        if (lines.isEmpty) return ar ? 'راجع البيانات اللي كتبتها.' : 'Check the details you entered.';
        return lines.join('\n');
      default:
        return ar ? 'حصل خطأ. جرب تاني.' : 'Something went wrong. Try again.';
    }
  }
}

/// What `/api/health/` reports. Nothing here is guessed on the device.
class ServerHealth {
  const ServerHealth({required this.aiConfigured, this.provider = '', this.model = ''});

  final bool aiConfigured;
  final String provider;
  final int id;
  final String email;
  final String fullName;
  final String phone;

  const User({required this.id, required this.email, this.fullName = '', this.phone = ''});

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: json['id'] as int,
        email: json['email'] as String? ?? '',
        fullName: json['full_name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
      );
}

class AuthResult {
  final User user;
  final String access;
  final String refresh;

  const AuthResult({required this.user, required this.access, required this.refresh});

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    final tokens = json['tokens'] as Map<String, dynamic>?;
    final access = (json['access'] ?? tokens?['access']) as String;
    final refresh = (json['refresh'] ?? tokens?['refresh']) as String;
    return AuthResult(
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      access: access,
      refresh: refresh,
    );
  }
}

class UserSettings {
  final String language;
  final String detailLevel;
  final double speechRate;
  final bool autoSpeakResults;
  final bool announceScreens;
  final bool highContrast;
  final bool largeText;
  final bool saveImages;

  const UserSettings({
    this.language = 'ar',
    this.detailLevel = 'detailed',
    this.speechRate = 0.5,
    this.autoSpeakResults = true,
    this.announceScreens = true,
    this.highContrast = false,
    this.largeText = true,
    this.saveImages = true,
  });

  factory UserSettings.fromJson(Map<String, dynamic> json) => UserSettings(
        language: json['language'] as String? ?? 'ar',
        detailLevel: json['detail_level'] as String? ?? 'detailed',
        speechRate: (json['speech_rate'] as num?)?.toDouble() ?? 0.5,
        autoSpeakResults: json['auto_speak_results'] as bool? ?? true,
        announceScreens: json['announce_screens'] as bool? ?? true,
        highContrast: json['high_contrast'] as bool? ?? false,
        largeText: json['large_text'] as bool? ?? true,
        saveImages: json['save_images'] as bool? ?? true,
      );

  UserSettings copyWith({
    String? language,
    String? detailLevel,
    double? speechRate,
    bool? autoSpeakResults,
    bool? announceScreens,
    bool? highContrast,
    bool? largeText,
    bool? saveImages,
  }) =>
      UserSettings(
        language: language ?? this.language,
        detailLevel: detailLevel ?? this.detailLevel,
        speechRate: speechRate ?? this.speechRate,
        autoSpeakResults: autoSpeakResults ?? this.autoSpeakResults,
        announceScreens: announceScreens ?? this.announceScreens,
        highContrast: highContrast ?? this.highContrast,
        largeText: largeText ?? this.largeText,
        saveImages: saveImages ?? this.saveImages,
      );

  Map<String, dynamic> toJson() => {
        'language': language,
        'detail_level': detailLevel,
        'speech_rate': speechRate,
        'auto_speak_results': autoSpeakResults,
        'announce_screens': announceScreens,
        'high_contrast': highContrast,
        'large_text': largeText,
        'save_images': saveImages,
      };
}

class EmergencyContact {
  final String name;
  final String phone;
  final String relationship;
  final bool notifyOnFailure;
  final String notes;

  const EmergencyContact({
    this.name = '',
    this.phone = '',
    this.relationship = '',
    this.notifyOnFailure = false,
    this.notes = '',
  });

  factory EmergencyContact.fromJson(Map<String, dynamic> json) => EmergencyContact(
        name: json['name'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        relationship: json['relationship'] as String? ?? '',
        notifyOnFailure: json['notify_on_failure'] as bool? ?? false,
        notes: json['notes'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
        'relationship': relationship,
        'notify_on_failure': notifyOnFailure,
        'notes': notes,
      };

  bool get isEmpty => name.isEmpty && phone.isEmpty;
}

class AnalysisSummary {
  final int id;
  final String status;
  final String question;
  final String preview;
  final DateTime createdAt;
  final bool hasImage;

  const AnalysisSummary({
    required this.id,
    required this.status,
    required this.question,
    required this.preview,
    required this.createdAt,
    required this.hasImage,
  });

  factory AnalysisSummary.fromJson(Map<String, dynamic> json) => AnalysisSummary(
        id: json['id'] as int,
        status: json['status'] as String? ?? 'success',
        question: json['question'] as String? ?? '',
        preview: json['preview'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
        hasImage: json['has_image'] as bool? ?? false,
      );
}

class Analysis {
  final int id;
  final String status;
  final String question;
  final String language;
  final String description;
  final String provider;
  final String model;
  final int latencyMs;
  final bool hasImage;
  final String errorCode;
  final String errorMessage;
  final DateTime createdAt;

  const Analysis({
    required this.id,
    required this.status,
    this.question = '',
    this.language = 'ar',
    this.description = '',
    this.provider = '',
    this.model = '',
    this.latencyMs = 0,
    this.hasImage = false,
    this.errorCode = '',
    this.errorMessage = '',
    required this.createdAt,
  });

  factory Analysis.fromJson(Map<String, dynamic> json) => Analysis(
        id: json['id'] as int,
        status: json['status'] as String? ?? 'success',
        question: json['question'] as String? ?? '',
        language: json['language'] as String? ?? 'ar',
        description: json['description'] as String? ?? '',
        provider: json['provider'] as String? ?? '',
        model: json['model'] as String? ?? '',
        latencyMs: json['latency_ms'] as int? ?? 0,
        hasImage: json['has_image'] as bool? ?? false,
        errorCode: json['error_code'] as String? ?? '',
        errorMessage: json['error_message'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
      );
}

/// One guess from the single-letter recognizer (top-3 list).
class LetterGuess {
  final String letter;
  final String nameAr;
  final String nameEn;
  final double probability;

  const LetterGuess({
    required this.letter,
    this.nameAr = '',
    this.nameEn = '',
    this.probability = 0,
  });

  factory LetterGuess.fromJson(Map<String, dynamic> json) => LetterGuess(
        letter: json['letter'] as String? ?? '',
        nameAr: json['name_ar'] as String? ?? '',
        nameEn: json['name_en'] as String? ?? '',
        probability: (json['probability'] as num?)?.toDouble() ?? 0,
      );
}

/// Result of POST /api/vision/letter/: one handwritten letter read by a small
/// CNN on the server (not by the scene-description model).
class LetterResult {
  final String letter;
  final String nameAr;
  final String nameEn;
  final double confidence;
  final List<LetterGuess> top3;
  final String speak;
  final String model;
  final int latencyMs;

  /// How many dots were merged into the letter (Arabic letters differ by dots).
  final int mergedDots;

  const LetterResult({
    required this.letter,
    this.nameAr = '',
    this.nameEn = '',
    this.confidence = 0,
    this.top3 = const <LetterGuess>[],
    this.speak = '',
    this.model = '',
    this.latencyMs = 0,
    this.mergedDots = 0,
  });

  factory LetterResult.fromJson(Map<String, dynamic> json) => LetterResult(
        letter: json['letter'] as String? ?? '',
        nameAr: json['name_ar'] as String? ?? '',
        nameEn: json['name_en'] as String? ?? '',
        confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
        top3: ((json['top3'] as List<dynamic>?) ?? const <dynamic>[])
            .map((e) => LetterGuess.fromJson(e as Map<String, dynamic>))
            .toList(),
        speak: json['speak'] as String? ?? '',
        model: json['model'] as String? ?? '',
        latencyMs: json['latency_ms'] as int? ?? 0,
        mergedDots:
            ((json['pipeline'] as Map<String, dynamic>?)?['merged_dots'] as int?) ?? 0,
      );

  /// What to say out loud. Below 70% the letter is said with a hedge, because
  /// the model is not sure and the user must not be told a guess as a fact.
  String spokenText({bool english = false}) {
    if (confidence >= 0.7) {
      return english ? 'The letter is $nameEn' : 'الحرف $nameAr';
    }
    return english
        ? 'It looks like $nameEn, but I am not sure'
        : 'أظن الحرف $nameAr، بس مش متأكد';
  }
}

class ApiException implements Exception {
  final String code;
  final String message;
  final bool retryable;

  /// Per-field messages from the backend's `details` (validation errors only).
  final Map<String, List<String>> fields;

  const ApiException(this.code, this.message, {this.retryable = false, this.fields = const {}});

  @override
  String toString() => 'ApiException($code): $message';

  static String _field(String key, bool ar) {
    const names = {
      'email': ['البريد الإلكتروني', 'Email'],
      'password': ['كلمة المرور', 'Password'],
      'password_confirm': ['تأكيد كلمة المرور', 'Password confirmation'],
      'full_name': ['الاسم', 'Name'],
      'phone': ['رقم الموبايل', 'Phone'],
    };
    final n = names[key];
    return n == null ? key : (ar ? n[0] : n[1]);
  }

  /// Known Django messages in Egyptian Arabic. Unknown ones are shown as sent.
  static String _msg(String m, bool ar) {
    if (!ar) return m;
    final l = m.toLowerCase();
    if (l.contains('too common')) return 'كلمة المرور دي شائعة أوي. اختار كلمة أصعب.';
    if (l.contains('entirely numeric')) return 'كلمة المرور مينفعش تبقى أرقام بس.';
    if (l.contains('too short')) return 'كلمة المرور قصيرة. لازم ٦ حروف على الأقل.';
    if (l.contains('no more than')) return 'النص طويل أوي. اختصره.';
    if (l.contains('too similar')) return 'كلمة المرور شبه بياناتك (الاسم أو الإيميل). غيّرها.';
    if (l.contains('already exists')) return 'الإيميل ده متسجل قبل كده. جرب تسجل دخول.';
    if (l.contains('do not match')) return 'كلمتين المرور مش زي بعض.';
    if (l.contains('valid email')) return 'اكتب بريد إلكتروني صحيح.';
    if (l.contains('may not be blank') || l.contains('required')) return 'الخانة دي مطلوبة.';
    return m;
  }

  List<String> _validationLines(bool ar) {
    final out = <String>[];
    fields.forEach((key, list) {
      for (final m in list) {
        out.add('${_field(key, ar)}: ${_msg(m, ar)}');
      }
    });
    return out;
  }

  /// Turn any backend error code into a sentence the app can speak.
  String spokenFor(String language) {
    final ar = language == 'ar';
    switch (code) {
      case 'not_authenticated':
      case 'permission_denied':
        return ar ? 'انتهت الجلسة. سجل الدخول من جديد.' : 'Your session ended. Please sign in again.';
      case 'ai_timeout':
        return ar ? 'الوصف اتأخر. جرب تاني.' : 'The description took too long. Try again.';
      case 'ai_unavailable':
      case 'ai_rate_limited':
        return ar
            ? 'خدمة الوصف مش متاحة دلوقتي. جرب بعد شوية.'
            : 'The description service is unavailable right now. Try again shortly.';
      case 'ai_unauthorized':
        return ar
            ? 'مفتاح خدمة الذكاء الاصطناعي مرفوض. راجع إعدادات السيرفر.'
            : 'The AI service rejected its key. Check the server settings.';
      case 'image_too_large':
        return ar ? 'الصورة كبيرة أوي. خليها أصغر من ٨ ميجا.' : 'That image is too large. Keep it under 8 MB.';
      case 'unsupported_image_type':
        return ar ? 'الصيغة دي مش مدعومة. استخدم صورة JPG أو PNG.' : 'That format is not supported. Use JPG or PNG.';
      case 'invalid_image':
        return ar ? 'الملف ده مش صورة سليمة.' : 'That file is not a valid image.';
      case 'throttled':
        return ar ? 'طلبات كتير. استنى دقيقة وجرب.' : 'Too many requests. Wait a minute and try again.';
      case 'offline':
        return ar ? 'مفيش اتصال بالإنترنت.' : 'No internet connection.';
      case 'server_unreachable':
        final base = ar
            ? 'مش قادر أوصل للسيرفر. الإنترنت شغال، بس السيرفر مش بيرد. راجع عنوان السيرفر أو جرب بعد شوية.'
            : 'Cannot reach the server. Your internet works, but the server is not answering. Check the server address or try again shortly.';
        // The technical reason (error type and server address) helps find the real cause.
        return message.isEmpty ? base : '$base\n[$message]';
      case 'validation_error':
        final lines = _validationLines(ar);
        if (lines.isEmpty) return ar ? 'راجع البيانات اللي كتبتها.' : 'Check the details you entered.';
        return lines.join('\n');
      default:
        return ar ? 'حصل خطأ. جرب تاني.' : 'Something went wrong. Try again.';
    }
  }
}

/// What `/api/health/` reports. Nothing here is guessed on the device.
class ServerHealth {
  const ServerHealth({required this.aiConfigured, this.provider = '', this.model = ''});

  final bool aiConfigured;
  final String provider;
  final String model;

  factory ServerHealth.fromJson(Map<String, dynamic> json) {
    final ai = (json['ai'] as Map?)?.cast<String, dynamic>() ?? const {};
    return ServerHealth(
      aiConfigured: ai['configured'] == true,
      provider: ai['provider'] as String? ?? '',
      model: ai['model'] as String? ?? '',
    );
  }
}

/// Result of the handwriting reader (separate from the scene description).
class HandwritingResult {
  final String text;
  final List<String> lines;
  final String language;
  final String engine;
  final String model;
  final int latencyMs;
  final bool unclear;

  const HandwritingResult({
    required this.text,
    this.lines = const [],
    this.language = 'ar',
    this.engine = '',
    this.model = '',
    this.latencyMs = 0,
    this.unclear = false,
  });

  factory HandwritingResult.fromJson(Map<String, dynamic> json) => HandwritingResult(
        text: json['text'] as String? ?? '',
        lines: (json['lines'] as List<dynamic>? ?? const [])
            .map((line) => line.toString())
            .toList(),
        language: json['language'] as String? ?? 'ar',
        engine: json['engine'] as String? ?? '',
        model: json['model'] as String? ?? '',
        latencyMs: (json['latency_ms'] as num?)?.toInt() ?? 0,
        unclear: json['unclear'] as bool? ?? false,
      );

  /// What to say out loud: a short lead-in, then the words on the page.
  String spoken(String language) {
    final lead = language == 'ar' ? 'المكتوب في الورقة:' : 'The handwriting says:';
    return '$lead $text';
  }
}
