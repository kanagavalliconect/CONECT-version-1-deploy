/// Models for the Hostel Management module.

class Hostel {
  final String id;
  final String collegeId;
  final String name;
  final String type; // 'BOYS' | 'GIRLS'
  final String address;
  final String? wardenName;
  final String? contactNo;
  final bool isActive;
  final String createdAt;

  Hostel({
    required this.id,
    required this.collegeId,
    required this.name,
    required this.type,
    required this.address,
    this.wardenName,
    this.contactNo,
    this.isActive = true,
    required this.createdAt,
  });

  bool get isBoys => type == 'BOYS';
  bool get isGirls => type == 'GIRLS';

  factory Hostel.fromJson(Map<String, dynamic> j) => Hostel(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        type: j['type']?.toString() ?? 'BOYS',
        address: j['address']?.toString() ?? '',
        wardenName: j['wardenName'],
        contactNo: j['contactNo'],
        isActive: j['isActive'] == true,
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class HostelRoom {
  final String id;
  final String collegeId;
  final String hostelId;
  final String roomNumber;
  final int floor;
  final int capacity;
  final String status; // 'ACTIVE' | 'MAINTENANCE' | 'INACTIVE'
  final int bedsCount;
  final List<HostelBed> beds;

  HostelRoom({
    required this.id,
    required this.collegeId,
    required this.hostelId,
    required this.roomNumber,
    required this.floor,
    required this.capacity,
    this.status = 'ACTIVE',
    this.bedsCount = 0,
    this.beds = const [],
  });

  int get occupiedBeds => beds.where((b) => b.isOccupied).length;
  int get availableBeds => capacity - occupiedBeds;

  factory HostelRoom.fromJson(Map<String, dynamic> j) => HostelRoom(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        hostelId: j['hostelId']?.toString() ?? '',
        roomNumber: j['roomNumber']?.toString() ?? '',
        floor: (j['floor'] as num?)?.toInt() ?? 0,
        capacity: (j['capacity'] as num?)?.toInt() ?? 0,
        status: j['status']?.toString() ?? 'ACTIVE',
        bedsCount: (j['_count']?['beds'] as num?)?.toInt() ?? 0,
        beds: (j['beds'] as List?)
                ?.map((e) => HostelBed.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class HostelBed {
  final String id;
  final String collegeId;
  final String roomId;
  final String bedNumber;
  final bool isOccupied;
  final String? studentId;
  final String? studentName;
  final String? studentAdmissionNo;

  HostelBed({
    required this.id,
    required this.collegeId,
    required this.roomId,
    required this.bedNumber,
    this.isOccupied = false,
    this.studentId,
    this.studentName,
    this.studentAdmissionNo,
  });

  factory HostelBed.fromJson(Map<String, dynamic> j) => HostelBed(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        roomId: j['roomId']?.toString() ?? '',
        bedNumber: j['bedNumber']?.toString() ?? '',
        isOccupied: j['isOccupied'] == true,
        studentId: j['studentId']?.toString(),
        studentName: j['student']?['name']?.toString(),
        studentAdmissionNo: j['student']?['studentId']?.toString(),
      );
}

class HostelAllotment {
  final String id;
  final String collegeId;
  final String studentId;
  final String studentName;
  final String studentAdmissionNo;
  final String hostelId;
  final String hostelName;
  final String hostelType;
  final String roomId;
  final String roomNumber;
  final String bedId;
  final String bedNumber;
  final String allotmentDate;
  final String status; // 'ACTIVE' | 'VACATED'
  final String? vacatedAt;
  final String createdAt;

  HostelAllotment({
    required this.id,
    required this.collegeId,
    required this.studentId,
    required this.studentName,
    required this.studentAdmissionNo,
    required this.hostelId,
    required this.hostelName,
    required this.hostelType,
    required this.roomId,
    required this.roomNumber,
    required this.bedId,
    required this.bedNumber,
    required this.allotmentDate,
    this.status = 'ACTIVE',
    this.vacatedAt,
    required this.createdAt,
  });

  bool get isActive => status == 'ACTIVE';

  factory HostelAllotment.fromJson(Map<String, dynamic> j) => HostelAllotment(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        studentName: j['student']?['name']?.toString() ?? '',
        studentAdmissionNo: j['student']?['studentId']?.toString() ?? '',
        hostelId: j['hostelId']?.toString() ?? '',
        hostelName: j['hostel']?['name']?.toString() ?? '',
        hostelType: j['hostel']?['type']?.toString() ?? '',
        roomId: j['roomId']?.toString() ?? '',
        roomNumber: j['room']?['roomNumber']?.toString() ?? '',
        bedId: j['bedId']?.toString() ?? '',
        bedNumber: j['bed']?['bedNumber']?.toString() ?? '',
        allotmentDate: j['allotmentDate']?.toString() ?? '',
        status: j['status']?.toString() ?? 'ACTIVE',
        vacatedAt: j['vacatedAt']?.toString(),
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class HostelApplication {
  final String id;
  final String collegeId;
  final String studentId;
  final String studentName;
  final String studentAdmissionNo;
  final String? hostelId;
  final String? hostelName;
  final String hostelType; // 'BOYS' | 'GIRLS'
  final String status; // 'PENDING' | 'APPROVED' | 'REJECTED'
  final String appliedAt;
  final String? reviewedAt;
  final String? reviewedByName;
  final String? remarks;
  final String createdAt;

  HostelApplication({
    required this.id,
    required this.collegeId,
    required this.studentId,
    required this.studentName,
    required this.studentAdmissionNo,
    this.hostelId,
    this.hostelName,
    required this.hostelType,
    this.status = 'PENDING',
    required this.appliedAt,
    this.reviewedAt,
    this.reviewedByName,
    this.remarks,
    required this.createdAt,
  });

  bool get isPending => status == 'PENDING';
  bool get isApproved => status == 'APPROVED';
  bool get isRejected => status == 'REJECTED';

  factory HostelApplication.fromJson(Map<String, dynamic> j) => HostelApplication(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        studentName: j['student']?['name']?.toString() ?? '',
        studentAdmissionNo: j['student']?['studentId']?.toString() ?? '',
        hostelId: j['hostelId']?.toString(),
        hostelName: j['hostel']?['name']?.toString(),
        hostelType: j['hostelType']?.toString() ?? 'BOYS',
        status: j['status']?.toString() ?? 'PENDING',
        appliedAt: j['appliedAt']?.toString() ?? '',
        reviewedAt: j['reviewedAt']?.toString(),
        reviewedByName: j['reviewedBy']?['name']?.toString(),
        remarks: j['remarks'],
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class HostelStats {
  final int totalHostels;
  final int totalRooms;
  final int totalBeds;
  final int occupiedBeds;
  final int availableBeds;
  final int totalHostelStudents;

  HostelStats({
    required this.totalHostels,
    required this.totalRooms,
    required this.totalBeds,
    required this.occupiedBeds,
    required this.availableBeds,
    required this.totalHostelStudents,
  });

  factory HostelStats.fromJson(Map<String, dynamic> j) => HostelStats(
        totalHostels: (j['totalHostels'] as num?)?.toInt() ?? 0,
        totalRooms: (j['totalRooms'] as num?)?.toInt() ?? 0,
        totalBeds: (j['totalBeds'] as num?)?.toInt() ?? 0,
        occupiedBeds: (j['occupiedBeds'] as num?)?.toInt() ?? 0,
        availableBeds: (j['availableBeds'] as num?)?.toInt() ?? 0,
        totalHostelStudents: (j['totalHostelStudents'] as num?)?.toInt() ?? 0,
      );
}
