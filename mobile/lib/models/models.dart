import '../config/app_config.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.role,
    required this.onboardingCompleted,
    this.emailVerified = true,
    this.fullName,
    this.usageType,
    this.professionGroup,
    this.themePreference = 'system',
    this.emailMarketingOptIn = false,
    this.inAppNotificationsEnabled = true,
  });

  final String id;
  final String email;
  final String role;
  final bool onboardingCompleted;
  final bool emailVerified;
  final String? fullName;
  final String? usageType;
  final String? professionGroup;
  final String themePreference;
  final bool emailMarketingOptIn;
  final bool inAppNotificationsEnabled;

  bool get isAdmin => role == 'admin';

  String get initials {
    final source = (fullName != null && fullName!.trim().isNotEmpty)
        ? fullName!.trim()
        : email;
    final parts = source.split(RegExp(r'[\s@._-]+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'IK';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory UserProfile.fromJson(Map<String, dynamic> j) {
    return UserProfile(
      id: (j['id'] as String?) ?? '',
      email: (j['email'] as String?) ?? '',
      role: (j['role'] as String?) ?? 'user',
      onboardingCompleted: j['onboarding_completed'] == true || j['onboarding_completed'] == 1,
      emailVerified: j['email_verified'] == true || j['email_verified'] == 1,
      fullName: j['full_name'] as String?,
      usageType: j['usage_type'] as String?,
      professionGroup: j['profession_group'] as String?,
      themePreference: (j['theme_preference'] as String?) ?? 'system',
      emailMarketingOptIn: j['email_marketing_opt_in'] == true || j['email_marketing_opt_in'] == 1,
      inAppNotificationsEnabled:
          j['in_app_notifications_enabled'] == null ||
          j['in_app_notifications_enabled'] == true ||
          j['in_app_notifications_enabled'] == 1,
    );
  }
}

class ProjectSummary {
  const ProjectSummary({
    required this.id,
    required this.name,
    this.province,
    this.district,
    this.settlementName,
    this.designTempC,
    this.windyRegion = false,
    this.operationMode = 1,
    this.totalFloors = 1,
    this.regime = '75/65/20',
    this.unit = 'W',
    this.settlementOverrideNote,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? province;
  final String? district;
  final String? settlementName;
  final double? designTempC;
  final bool windyRegion;
  final int operationMode;
  final int totalFloors;
  final String regime;
  final String unit;
  final String? settlementOverrideNote;
  final String? updatedAt;

  String get displayLocation {
    final s = settlementName ?? district ?? '';
    final p = province ?? '';
    if (s.isNotEmpty && p.isNotEmpty && s.toLowerCase() != p.toLowerCase()) {
      return '$p / $s';
    }
    return s.isNotEmpty ? s : (p.isNotEmpty ? p : 'Konum seçilmedi');
  }

  factory ProjectSummary.fromJson(Map<String, dynamic> j) {
    return ProjectSummary(
      id: (j['id'] as String?) ?? '',
      name: (j['name'] as String?) ?? 'İsimsiz Proje',
      province: j['province'] as String?,
      district: j['district'] as String?,
      settlementName: j['settlement_name'] as String?,
      designTempC: (j['design_temp_c'] as num?)?.toDouble(),
      windyRegion: j['windy_region'] == true || j['windy_region'] == 1,
      operationMode: (j['operation_mode'] as num?)?.toInt() ?? 1,
      totalFloors: (j['total_floors'] as num?)?.toInt() ?? 1,
      regime: (j['regime'] as String?) ?? '75/65/20',
      unit: (j['unit'] as String?) ?? 'W',
      settlementOverrideNote: j['settlement_override_note'] as String?,
      updatedAt: j['updated_at'] as String?,
    );
  }
}

class RoomModel {
  const RoomModel({
    required this.id,
    required this.projectId,
    required this.name,
    this.floorNo = 1,
    this.indoorTempC = 20.0,
    this.areaM2,
    this.heightM,
    this.orientation = 'K',
  });

  final String id;
  final String projectId;
  final String name;
  final int floorNo;
  final double indoorTempC;
  final double? areaM2;
  final double? heightM;
  final String orientation;

  factory RoomModel.fromJson(Map<String, dynamic> j) {
    return RoomModel(
      id: (j['id'] as String?) ?? '',
      projectId: (j['project_id'] as String?) ?? '',
      name: (j['name'] as String?) ?? 'Mahal',
      floorNo: (j['floor_no'] as num?)?.toInt() ?? 1,
      indoorTempC: (j['indoor_temp_c'] as num?)?.toDouble() ?? 20.0,
      areaM2: (j['area_m2'] as num?)?.toDouble(),
      heightM: (j['height_m'] as num?)?.toDouble(),
      orientation: (j['orientation'] as String?) ?? 'K',
    );
  }
}

class ElementModel {
  const ElementModel({
    required this.id,
    required this.roomId,
    required this.symbol,
    required this.grossAreaM2,
    this.deductedAreaM2 = 0,
    this.kKcalM2hC,
    this.uWM2K,
    this.orientation,
    this.adjacentTempC,
  });

  final String id;
  final String roomId;
  final String symbol;
  final double grossAreaM2;
  final double deductedAreaM2;
  final double? kKcalM2hC;
  final double? uWM2K;
  final String? orientation;
  final double? adjacentTempC;

  factory ElementModel.fromJson(Map<String, dynamic> j) {
    return ElementModel(
      id: (j['id'] as String?) ?? '',
      roomId: (j['room_id'] as String?) ?? '',
      symbol: (j['symbol'] as String?) ?? 'DD',
      grossAreaM2: (j['gross_area_m2'] as num?)?.toDouble() ?? 0,
      deductedAreaM2: (j['deducted_area_m2'] as num?)?.toDouble() ?? 0,
      kKcalM2hC: (j['k_kcal_m2h_c'] as num?)?.toDouble(),
      uWM2K: (j['u_w_m2k'] as num?)?.toDouble(),
      orientation: j['orientation'] as String?,
      adjacentTempC: (j['adjacent_temp_c'] as num?)?.toDouble(),
    );
  }
}

class ProjectDetail {
  const ProjectDetail({
    required this.project,
    required this.rooms,
    required this.elements,
    this.latestSnapshot,
  });

  final ProjectSummary project;
  final List<RoomModel> rooms;
  final List<ElementModel> elements;
  final Map<String, dynamic>? latestSnapshot;

  factory ProjectDetail.fromJson(Map<String, dynamic> j) {
    return ProjectDetail(
      project: ProjectSummary.fromJson(j['project'] as Map<String, dynamic>),
      rooms: (j['rooms'] as List<dynamic>? ?? const [])
          .map((e) => RoomModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      elements: (j['elements'] as List<dynamic>? ?? const [])
          .map((e) => ElementModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      latestSnapshot: j['latest_snapshot'] as Map<String, dynamic>?,
    );
  }
}

class SettlementInfo {
  const SettlementInfo({
    required this.name,
    this.designTempC,
    this.windyRegion = false,
    this.isFlagged = false,
    this.suggestedTempC,
    this.suggestedWindyRegion,
    this.rawText,
  });

  final String name;
  final double? designTempC;
  final bool windyRegion;
  final bool isFlagged;
  final double? suggestedTempC;
  final bool? suggestedWindyRegion;
  final String? rawText;

  double get effectiveTempC => suggestedTempC ?? designTempC ?? -6.0;

  factory SettlementInfo.fromJson(Map<String, dynamic> j) {
    return SettlementInfo(
      name: (j['name'] as String?) ?? '',
      designTempC: (j['design_temp_c'] as num?)?.toDouble(),
      windyRegion: j['windy_region'] == true,
      isFlagged: j['is_flagged'] == true,
      suggestedTempC: (j['suggested_temp_c'] as num?)?.toDouble(),
      suggestedWindyRegion: j['suggested_windy_region'] as bool?,
      rawText: j['raw_text'] as String?,
    );
  }
}

class MaterialInfo {
  const MaterialInfo({
    required this.code,
    required this.name,
    required this.lambdaWMK,
    this.category = '',
  });

  final String code;
  final String name;
  final double lambdaWMK;
  final String category;

  factory MaterialInfo.fromJson(Map<String, dynamic> j) {
    final lW = (j['lambda_W_mK'] as num?)?.toDouble() ??
        (((j['lambda_kcal_mhC'] as num?)?.toDouble() ?? 0.5) *
            AppConfig.kcalPerHourToW);
    return MaterialInfo(
      code: (j['code'] ?? j['material_code'] ?? '').toString(),
      name: (j['name'] ?? j['material_name'] ?? 'Malzeme').toString(),
      lambdaWMK: lW,
      category: (j['category'] ?? '').toString(),
    );
  }
}

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.priority,
    required this.isRead,
    this.linkUrl,
    this.createdAt,
  });

  final String id;
  final String title;
  final String body;
  final String priority;
  final bool isRead;
  final String? linkUrl;
  final String? createdAt;

  bool get isCritical => priority == 'critical_banner';

  factory NotificationItem.fromJson(Map<String, dynamic> j) {
    return NotificationItem(
      id: (j['id'] as String?) ?? '',
      title: (j['title'] as String?) ?? '',
      body: (j['body'] as String?) ?? '',
      priority: (j['priority'] as String?) ?? 'normal',
      isRead: j['is_read'] == true || j['is_read'] == 1,
      linkUrl: j['link_url'] as String?,
      createdAt: j['created_at'] as String?,
    );
  }
}

class NotificationsResponse {
  const NotificationsResponse({
    required this.unreadCount,
    required this.criticalBanners,
    required this.items,
  });

  final int unreadCount;
  final List<NotificationItem> criticalBanners;
  final List<NotificationItem> items;

  factory NotificationsResponse.fromJson(Map<String, dynamic> j) {
    return NotificationsResponse(
      unreadCount: (j['unread_count'] as num?)?.toInt() ?? 0,
      criticalBanners: (j['critical_banners'] as List<dynamic>? ?? const [])
          .map((e) => NotificationItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      items: (j['items'] as List<dynamic>? ?? const [])
          .map((e) => NotificationItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.category,
    required this.subject,
    required this.message,
    required this.status,
    this.email,
    this.adminNote,
    this.createdAt,
  });

  final String id;
  final String category;
  final String subject;
  final String message;
  final String status;
  final String? email;
  final String? adminNote;
  final String? createdAt;

  factory SupportTicket.fromJson(Map<String, dynamic> j) {
    return SupportTicket(
      id: (j['id'] as String?) ?? '',
      category: (j['category'] as String?) ?? 'other',
      subject: (j['subject'] as String?) ?? '',
      message: (j['message'] as String?) ?? '',
      status: (j['status'] as String?) ?? 'open',
      email: j['email'] as String?,
      adminNote: j['admin_note'] as String?,
      createdAt: j['created_at'] as String?,
    );
  }
}

class EmailLogItem {
  const EmailLogItem({
    required this.id,
    required this.templateName,
    required this.recipientEmail,
    required this.status,
    this.subject,
    this.errorMessage,
    this.createdAt,
  });

  final String id;
  final String templateName;
  final String recipientEmail;
  final String status;
  final String? subject;
  final String? errorMessage;
  final String? createdAt;

  factory EmailLogItem.fromJson(Map<String, dynamic> j) {
    return EmailLogItem(
      id: (j['id'] as String?) ?? '',
      templateName: (j['template_name'] as String?) ?? '',
      recipientEmail: (j['recipient_email'] as String?) ?? '',
      status: (j['status'] as String?) ?? '',
      subject: j['subject'] as String?,
      errorMessage: j['error_message'] as String?,
      createdAt: j['created_at'] as String?,
    );
  }
}
