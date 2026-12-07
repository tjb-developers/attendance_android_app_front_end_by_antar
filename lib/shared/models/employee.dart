import '../../core/network/api_client.dart';
import 'office.dart';

class Employee {
  final String id;
  final String employeeCode;
  final String fullName;
  final String designation;
  final String email;
  final String mobileNumber;
  final String officeId;
  final Office? assignedOffice;
  final String? profilePhotoUrl;
  final DateTime? dateOfBirth;
  final String? residentialAddress;
  final String? locality;
  final String? city;
  final String? stateName;
  final String? pinCode;
  final String role;
  final String status;

  const Employee({
    required this.id,
    required this.employeeCode,
    required this.fullName,
    required this.designation,
    required this.email,
    required this.mobileNumber,
    required this.officeId,
    this.assignedOffice,
    this.profilePhotoUrl,
    this.dateOfBirth,
    this.residentialAddress,
    this.locality,
    this.city,
    this.stateName,
    this.pinCode,
    this.role = 'employee',
    this.status = 'active',
  });

  factory Employee.fromJson(Map<String, dynamic> json, {Office? office}) {
    final dobRaw = json['date_of_birth'] ?? json['emp_DOB'];
    final rawPhoto = (json['emp_photo_url'] ??
            json['photo_url'] ??
            json['profile_photo_url'] ??
            json['profilePhotoUrl'])
        ?.toString()
        .trim();
    String? photoUrl =
        (rawPhoto != null && rawPhoto.isNotEmpty && rawPhoto != 'null')
            ? rawPhoto
            : null;
    if (photoUrl != null &&
        photoUrl.startsWith('/') &&
        ApiConfig.isConfigured) {
      final base = Uri.tryParse(ApiConfig.baseUrl);
      if (base != null && base.hasScheme && base.hasAuthority) {
        photoUrl = '${base.origin}$photoUrl';
      }
    }
    final addressParts = [
      json['emp_locality'],
      json['emp_city'],
      json['emp_state'],
      json['emp_pin'],
    ]
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
    final fallbackAddress =
        addressParts.isNotEmpty ? addressParts.join(', ') : null;

    return Employee(
      id: (json['id'] ?? '').toString(),
      employeeCode:
          (json['employee_code'] ?? json['employeeCode'] ?? '').toString(),
      fullName:
          (json['emp_name'] ??
                  json['full_name'] ??
                  json['fullName'] ??
                  json['name'] ??
                  '')
              .toString(),
      designation:
          (json['emp_desig'] ?? json['designation'] ?? '').toString(),
      email: (json['emp_email'] ?? json['email'] ?? '').toString(),
      mobileNumber:
          (json['emp_phone'] ??
                  json['mobile_number'] ??
                  json['mobileNumber'] ??
                  json['phone'] ??
                  '')
              .toString(),
      officeId: (json['office_id'] ?? json['officeId'] ?? '').toString(),
      assignedOffice: office,
      profilePhotoUrl: photoUrl,
      dateOfBirth:
          dobRaw != null ? DateTime.tryParse(dobRaw.toString()) : null,
      residentialAddress:
          (json['residential_address'] ?? json['address'] ?? fallbackAddress)
              ?.toString(),
      locality: json['emp_locality']?.toString(),
      city: json['emp_city']?.toString(),
      stateName: json['emp_state']?.toString(),
      pinCode: json['emp_pin']?.toString(),
      role: (json['role'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
    );
  }

  Employee copyWith({
    String? fullName,
    String? email,
    String? mobileNumber,
    String? profilePhotoUrl,
    DateTime? dateOfBirth,
    String? residentialAddress,
    String? locality,
    String? city,
    String? stateName,
    String? pinCode,
  }) {
    return Employee(
      id: id,
      employeeCode: employeeCode,
      fullName: fullName ?? this.fullName,
      designation: designation, // Non-editable by employee
      email: email ?? this.email,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      officeId: officeId, // Non-editable by employee
      assignedOffice: assignedOffice,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      residentialAddress: residentialAddress ?? this.residentialAddress,
      locality: locality ?? this.locality,
      city: city ?? this.city,
      stateName: stateName ?? this.stateName,
      pinCode: pinCode ?? this.pinCode,
      role: role, // Non-editable by employee
      status: status,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_code': employeeCode,
      'full_name': fullName,
      'designation': designation,
      'email': email,
      'mobile_number': mobileNumber,
      'office_id': officeId,
      'profile_photo_url': profilePhotoUrl,
      'date_of_birth': dateOfBirth?.toIso8601String(),
      'residential_address': residentialAddress,
      'emp_locality': locality,
      'emp_city': city,
      'emp_state': stateName,
      'emp_pin': pinCode,
      'role': role,
      'status': status,
    };
  }
}
