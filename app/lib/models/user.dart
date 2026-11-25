import 'service_category.dart';

enum AccountType { client, professional, admin }

class AppUser {
  final String id;
  final String name;
  final String email;
  final String phone;
  final AccountType type;
  final String? city;
  final String? bio;
  final bool approved;
  final String? profilePhotoUrl;
  final List<ServiceCategory> serviceCategories;
  final List<String> servingCities;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.type,
    this.city,
    this.bio,
    this.approved = true,
    this.profilePhotoUrl,
    this.serviceCategories = const [],
    this.servingCities = const [],
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final profile = json['professional_profile'] as Map<String, dynamic>?;

    return AppUser(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      type: accountTypeFromApi(json['type']?.toString()),
      city: json['city']?.toString(),
      bio: json['bio']?.toString(),
      approved: json['status'] != null
          ? json['status'].toString().toUpperCase() == 'ATIVO'
          : json['approved'] == true || json['approved'] == 1,
      profilePhotoUrl: json['profile_photo_url']?.toString(),
      serviceCategories: _parseCategories(profile?['service_categories']),
      servingCities: _parseCities(json['serving_cities']),
    );
  }

  factory AppUser.fromCache(Map<String, dynamic> json) {
    return AppUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      type: accountTypeFromApi(json['type']?.toString()),
      city: json['city']?.toString(),
      bio: json['bio']?.toString(),
      approved: json['approved'] == true,
      profilePhotoUrl: json['profile_photo_url']?.toString(),
      serviceCategories: _parseCategories(json['service_categories']),
      servingCities: _parseCities(json['serving_cities']),
    );
  }

  static List<String> _parseCities(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static List<ServiceCategory> _parseCategories(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ServiceCategory.fromJson)
        .where((c) => c.name.isNotEmpty)
        .toList();
  }

  Map<String, dynamic> toCacheJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'type': type.apiValue,
        'city': city,
        'bio': bio,
        'approved': approved,
        'profile_photo_url': profilePhotoUrl,
        'service_categories': serviceCategories.map((c) => c.toJson()).toList(),
        'serving_cities': servingCities,
      };

  AppUser copyWith({
    String? name,
    String? email,
    String? phone,
    String? city,
    String? bio,
    bool? approved,
    String? profilePhotoUrl,
    List<ServiceCategory>? serviceCategories,
    List<String>? servingCities,
  }) {
    return AppUser(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      type: type,
      city: city ?? this.city,
      bio: bio ?? this.bio,
      approved: approved ?? this.approved,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      serviceCategories: serviceCategories ?? this.serviceCategories,
      servingCities: servingCities ?? this.servingCities,
    );
  }
}

AccountType accountTypeFromApi(String? value) {
  switch (value) {
    case 'professional':
      return AccountType.professional;
    case 'admin':
      return AccountType.admin;
    default:
      return AccountType.client;
  }
}

extension AccountTypeApi on AccountType {
  String get apiValue => switch (this) {
        AccountType.client => 'client',
        AccountType.professional => 'professional',
        AccountType.admin => 'admin',
      };
}
