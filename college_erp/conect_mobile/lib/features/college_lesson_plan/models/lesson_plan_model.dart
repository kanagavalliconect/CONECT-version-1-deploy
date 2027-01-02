import 'package:meta/meta.dart';

enum LessonPlanApprovalStatus {
  draft,
  submitted,
  underReview,
  approved,
  revisionRequested,
  rejected,
}

extension LessonPlanApprovalStatusX on LessonPlanApprovalStatus {
  String get value => const {
    LessonPlanApprovalStatus.draft: 'DRAFT',
    LessonPlanApprovalStatus.submitted: 'SUBMITTED',
    LessonPlanApprovalStatus.underReview: 'UNDER_REVIEW',
    LessonPlanApprovalStatus.approved: 'APPROVED',
    LessonPlanApprovalStatus.revisionRequested: 'REVISION_REQUESTED',
    LessonPlanApprovalStatus.rejected: 'REJECTED',
  }[this]!;

  static LessonPlanApprovalStatus fromValue(String v) => const {
    'DRAFT': LessonPlanApprovalStatus.draft,
    'SUBMITTED': LessonPlanApprovalStatus.submitted,
    'UNDER_REVIEW': LessonPlanApprovalStatus.underReview,
    'APPROVED': LessonPlanApprovalStatus.approved,
    'REVISION_REQUESTED': LessonPlanApprovalStatus.revisionRequested,
    'REJECTED': LessonPlanApprovalStatus.rejected,
  }[v]!;
}

enum LessonPlanExecutionStatus {
  notStarted,
  inProgress,
  completed,
}

extension LessonPlanExecutionStatusX on LessonPlanExecutionStatus {
  String get value => const {
    LessonPlanExecutionStatus.notStarted: 'NOT_STARTED',
    LessonPlanExecutionStatus.inProgress: 'IN_PROGRESS',
    LessonPlanExecutionStatus.completed: 'COMPLETED',
  }[this]!;

  static LessonPlanExecutionStatus fromValue(String v) => const {
    'NOT_STARTED': LessonPlanExecutionStatus.notStarted,
    'IN_PROGRESS': LessonPlanExecutionStatus.inProgress,
    'COMPLETED': LessonPlanExecutionStatus.completed,
  }[v]!;
}

class LessonPlanModel {
  final String id;
  final String collegeId;
  final String academicYearId;
  final String? termId;
  final String courseOfferingId;
  final String semesterId;
  final String subjectId;
  final String staffId;
  final String? batchDivision;
  final String? unit;
  final String? chapter;
  final String topic;
  final String? lessonTitle;
  final String? learningObjectives;
  final String? previousKnowledge;
  final String? teachingMethodology;
  final String? teachingAids;
  final String? learningMaterials;
  final String? classroomActivities;
  final String? studentActivities;
  final String? homework;
  final String? assessmentMethod;
  final String? expectedLearningOutcomes;
  final DateTime plannedStartDate;
  final DateTime plannedEndDate;
  final int? numberOfPeriods;
  final String? referenceMaterials;
  final LessonPlanApprovalStatus approvalStatus;
  final LessonPlanExecutionStatus executionStatus;
  final bool isPublished;
  final DateTime? submissionDate;
  final DateTime? actualCompletionDate;
  final String? adminComments;
  final DateTime createdAt;
  final DateTime updatedAt;

  final List<LessonPlanObjectiveModel> objectives;
  final List<LessonPlanResourceModel> resources;
  final List<LessonPlanActivityModel> activities;
  final List<LessonPlanAssessmentModel> assessments;
  final List<LessonPlanAttachmentModel> attachments;
  final List<LessonPlanApprovalModel> approvals;
  final LessonPlanProgressModel? progress;
  final LessonPlanHistoryModel? lastHistory;

  final LessonPlanSubjectModel? subject;
  final LessonPlanStaffModel? staff;
  final LessonPlanSemesterModel? semester;

  LessonPlanModel({
    required this.id,
    required this.collegeId,
    required this.academicYearId,
    this.termId,
    required this.courseOfferingId,
    required this.semesterId,
    required this.subjectId,
    required this.staffId,
    this.batchDivision,
    this.unit,
    this.chapter,
    required this.topic,
    this.lessonTitle,
    this.learningObjectives,
    this.previousKnowledge,
    this.teachingMethodology,
    this.teachingAids,
    this.learningMaterials,
    this.classroomActivities,
    this.studentActivities,
    this.homework,
    this.assessmentMethod,
    this.expectedLearningOutcomes,
    required this.plannedStartDate,
    required this.plannedEndDate,
    this.numberOfPeriods,
    this.referenceMaterials,
    required this.approvalStatus,
    required this.executionStatus,
    required this.isPublished,
    this.submissionDate,
    this.actualCompletionDate,
    this.adminComments,
    required this.createdAt,
    required this.updatedAt,
    this.objectives = const [],
    this.resources = const [],
    this.activities = const [],
    this.assessments = const [],
    this.attachments = const [],
    this.approvals = const [],
    this.progress,
    this.subject,
    this.staff,
    this.semester,
    this.lastHistory,
  });

  factory LessonPlanModel.fromJson(Map<String, dynamic> json) {
    return LessonPlanModel(
      id: json['id'] as String? ?? '',
      collegeId: json['collegeId'] as String? ?? '',
      academicYearId: json['academicYearId'] as String? ?? '',
      termId: json['termId'] as String?,
      courseOfferingId: json['courseOfferingId'] as String? ?? '',
      semesterId: json['semesterId'] as String? ?? '',
      subjectId: json['subjectId'] as String? ?? '',
      staffId: json['staffId'] as String? ?? '',
      batchDivision: json['batchDivision'] as String?,
      unit: json['unit'] as String?,
      chapter: json['chapter'] as String?,
      topic: json['topic'] as String? ?? '',
      lessonTitle: json['lessonTitle'] as String?,
      learningObjectives: json['learningObjectives'] as String?,
      previousKnowledge: json['previousKnowledge'] as String?,
      teachingMethodology: json['teachingMethodology'] as String?,
      teachingAids: json['teachingAids'] as String?,
      learningMaterials: json['learningMaterials'] as String?,
      classroomActivities: json['classroomActivities'] as String?,
      studentActivities: json['studentActivities'] as String?,
      homework: json['homework'] as String?,
      assessmentMethod: json['assessmentMethod'] as String?,
      expectedLearningOutcomes: json['expectedLearningOutcomes'] as String?,
      plannedStartDate: DateTime.tryParse(json['plannedStartDate'] as String? ?? '') ?? DateTime.now(),
      plannedEndDate: DateTime.tryParse(json['plannedEndDate'] as String? ?? '') ?? DateTime.now(),
      numberOfPeriods: (json['numberOfPeriods'] as num?)?.toInt(),
      referenceMaterials: json['referenceMaterials'] as String?,
      approvalStatus: LessonPlanApprovalStatusX.fromValue(
        json['approvalStatus'] as String? ?? 'DRAFT',
      ),
      executionStatus: LessonPlanExecutionStatusX.fromValue(
        json['executionStatus'] as String? ?? 'NOT_STARTED',
      ),
      isPublished: json['isPublished'] == true,
      submissionDate: json['submissionDate'] != null
          ? DateTime.tryParse(json['submissionDate'] as String)
          : null,
      actualCompletionDate: json['actualCompletionDate'] != null
          ? DateTime.tryParse(json['actualCompletionDate'] as String)
          : null,
      adminComments: json['adminComments'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
      objectives: (json['objectives'] as List? ?? [])
          .map((e) => LessonPlanObjectiveModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      resources: (json['resources'] as List? ?? [])
          .map((e) => LessonPlanResourceModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      activities: (json['activities'] as List? ?? [])
          .map((e) => LessonPlanActivityModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      assessments: (json['assessments'] as List? ?? [])
          .map((e) => LessonPlanAssessmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      attachments: (json['attachments'] as List? ?? [])
          .map((e) => LessonPlanAttachmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      approvals: (json['approvals'] as List? ?? [])
          .map((e) => LessonPlanApprovalModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      progress: json['progress'] != null
          ? LessonPlanProgressModel.fromJson(
              json['progress'] as Map<String, dynamic>,
            )
          : null,
      subject: json['subject'] != null
          ? LessonPlanSubjectModel.fromJson(
              json['subject'] as Map<String, dynamic>,
            )
          : null,
      staff: json['staff'] != null
          ? LessonPlanStaffModel.fromJson(
              json['staff'] as Map<String, dynamic>,
            )
          : null,
      semester: json['semester'] != null
          ? LessonPlanSemesterModel.fromJson(
              json['semester'] as Map<String, dynamic>,
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'collegeId': collegeId,
    'academicYearId': academicYearId,
    'termId': termId,
    'courseOfferingId': courseOfferingId,
    'semesterId': semesterId,
    'subjectId': subjectId,
    'staffId': staffId,
    'batchDivision': batchDivision,
    'unit': unit,
    'chapter': chapter,
    'topic': topic,
    'lessonTitle': lessonTitle,
    'learningObjectives': learningObjectives,
    'previousKnowledge': previousKnowledge,
    'teachingMethodology': teachingMethodology,
    'teachingAids': teachingAids,
    'learningMaterials': learningMaterials,
    'classroomActivities': classroomActivities,
    'studentActivities': studentActivities,
    'homework': homework,
    'assessmentMethod': assessmentMethod,
    'expectedLearningOutcomes': expectedLearningOutcomes,
    'plannedStartDate': plannedStartDate.toIso8601String(),
    'plannedEndDate': plannedEndDate.toIso8601String(),
    'numberOfPeriods': numberOfPeriods,
    'referenceMaterials': referenceMaterials,
    'approvalStatus': approvalStatus.value,
    'executionStatus': executionStatus.value,
    'isPublished': isPublished,
    'submissionDate': submissionDate?.toIso8601String(),
    'actualCompletionDate': actualCompletionDate?.toIso8601String(),
    'adminComments': adminComments,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };
}

class LessonPlanObjectiveModel {
  final String id;
  final String lessonPlanId;
  final String description;
  final int order;

  LessonPlanObjectiveModel({
    required this.id,
    required this.lessonPlanId,
    required this.description,
    required this.order,
  });

  factory LessonPlanObjectiveModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanObjectiveModel(
        id: json['id'] as String,
        lessonPlanId: json['lessonPlanId'] as String,
        description: json['description'] as String,
        order: (json['order'] as num?)?.toInt() ?? 1,
      );
}

class LessonPlanResourceModel {
  final String id;
  final String lessonPlanId;
  final String title;
  final String? type;
  final String? url;

  LessonPlanResourceModel({
    required this.id,
    required this.lessonPlanId,
    required this.title,
    this.type,
    this.url,
  });

  factory LessonPlanResourceModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanResourceModel(
        id: json['id'] as String,
        lessonPlanId: json['lessonPlanId'] as String,
        title: json['title'] as String,
        type: json['type'] as String?,
        url: json['url'] as String?,
      );
}

class LessonPlanActivityModel {
  final String id;
  final String lessonPlanId;
  final String title;
  final String? description;
  final int order;

  LessonPlanActivityModel({
    required this.id,
    required this.lessonPlanId,
    required this.title,
    this.description,
    required this.order,
  });

  factory LessonPlanActivityModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanActivityModel(
        id: json['id'] as String,
        lessonPlanId: json['lessonPlanId'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        order: (json['order'] as num?)?.toInt() ?? 1,
      );
}

class LessonPlanAssessmentModel {
  final String id;
  final String lessonPlanId;
  final String? type;
  final String? description;
  final int? marks;

  LessonPlanAssessmentModel({
    required this.id,
    required this.lessonPlanId,
    this.type,
    this.description,
    this.marks,
  });

  factory LessonPlanAssessmentModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanAssessmentModel(
        id: json['id'] as String,
        lessonPlanId: json['lessonPlanId'] as String,
        type: json['type'] as String?,
        description: json['description'] as String?,
        marks: (json['marks'] as num?)?.toInt(),
      );
}

class LessonPlanAttachmentModel {
  final String id;
  final String lessonPlanId;
  final String fileName;
  final String fileUrl;
  final int? fileSize;
  final String? mimeType;
  final DateTime uploadedAt;

  LessonPlanAttachmentModel({
    required this.id,
    required this.lessonPlanId,
    required this.fileName,
    required this.fileUrl,
    this.fileSize,
    this.mimeType,
    required this.uploadedAt,
  });

  factory LessonPlanAttachmentModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanAttachmentModel(
        id: json['id'] as String? ?? '',
        lessonPlanId: json['lessonPlanId'] as String? ?? '',
        fileName: json['fileName'] as String? ?? '',
        fileUrl: json['fileUrl'] as String? ?? '',
        fileSize: (json['fileSize'] as num?)?.toInt(),
        mimeType: json['mimeType'] as String?,
        uploadedAt: DateTime.tryParse(json['uploadedAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class LessonPlanApprovalModel {
  final String id;
  final String lessonPlanId;
  final String status;
  final String? remarks;
  final String? reviewedBy;
  final String? reviewedByName;
  final DateTime? reviewedAt;

  LessonPlanApprovalModel({
    required this.id,
    required this.lessonPlanId,
    required this.status,
    this.remarks,
    this.reviewedBy,
    this.reviewedByName,
    this.reviewedAt,
  });

  factory LessonPlanApprovalModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanApprovalModel(
        id: json['id'] as String? ?? '',
        lessonPlanId: json['lessonPlanId'] as String? ?? '',
        status: json['status'] as String? ?? 'DRAFT',
        remarks: json['remarks'] as String?,
        reviewedBy: json['reviewedBy'] as String?,
        reviewedByName: json['reviewedByName'] as String?,
        reviewedAt: json['reviewedAt'] != null
            ? DateTime.tryParse(json['reviewedAt'] as String)
            : null,
      );
}

class LessonPlanProgressModel {
  final String id;
  final String lessonPlanId;
  final String status;
  final String? teachingNotes;
  final String? studentUnderstanding;
  final String? learningDifficulties;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? actualCompletionDate;
  final DateTime updatedAt;

  LessonPlanProgressModel({
    required this.id,
    required this.lessonPlanId,
    required this.status,
    this.teachingNotes,
    this.studentUnderstanding,
    this.learningDifficulties,
    this.startedAt,
    this.completedAt,
    this.actualCompletionDate,
    required this.updatedAt,
  });

  factory LessonPlanProgressModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanProgressModel(
        id: json['id'] as String? ?? '',
        lessonPlanId: json['lessonPlanId'] as String? ?? '',
        status: json['status'] as String? ?? 'NOT_STARTED',
        teachingNotes: json['teachingNotes'] as String?,
        studentUnderstanding: json['studentUnderstanding'] as String?,
        learningDifficulties: json['learningDifficulties'] as String?,
        startedAt: json['startedAt'] != null
            ? DateTime.tryParse(json['startedAt'] as String)
            : null,
        completedAt: json['completedAt'] != null
            ? DateTime.tryParse(json['completedAt'] as String)
            : null,
        actualCompletionDate: json['actualCompletionDate'] != null
            ? DateTime.tryParse(json['actualCompletionDate'] as String)
            : null,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class LessonPlanHistoryModel {
  final String id;
  final String lessonPlanId;
  final String action;
  final String? actorId;
  final String? actorName;
  final String? actorRole;
  final dynamic metadata;
  final DateTime createdAt;

  LessonPlanHistoryModel({
    required this.id,
    required this.lessonPlanId,
    required this.action,
    this.actorId,
    this.actorName,
    this.actorRole,
    this.metadata,
    required this.createdAt,
  });

  factory LessonPlanHistoryModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanHistoryModel(
        id: json['id'] as String,
        lessonPlanId: json['lessonPlanId'] as String,
        action: json['action'] as String,
        actorId: json['actorId'] as String?,
        actorName: json['actorName'] as String?,
        actorRole: json['actorRole'] as String?,
        metadata: json['metadata'],
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class LessonPlanSubjectModel {
  final String id;
  final String name;
  final String? code;

  LessonPlanSubjectModel({
    required this.id,
    required this.name,
    this.code,
  });

  factory LessonPlanSubjectModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanSubjectModel(
        id: json['id'] as String,
        name: json['name'] as String,
        code: json['code'] as String?,
      );
}

class LessonPlanStaffModel {
  final String id;
  final String name;
  final String? employeeId;
  final String? email;

  LessonPlanStaffModel({
    required this.id,
    required this.name,
    this.employeeId,
    this.email,
  });

  factory LessonPlanStaffModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanStaffModel(
        id: json['id'] as String,
        name: json['name'] as String,
        employeeId: json['employeeId'] as String?,
        email: json['email'] as String?,
      );
}

class LessonPlanSemesterModel {
  final String id;
  final String name;
  final int? semesterNumber;

  LessonPlanSemesterModel({
    required this.id,
    required this.name,
    this.semesterNumber,
  });

  factory LessonPlanSemesterModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanSemesterModel(
        id: json['id'] as String,
        name: json['name'] as String,
        semesterNumber: (json['semesterNumber'] as num?)?.toInt(),
      );
}

class LessonPlanStatsModel {
  final int total;
  final int drafts;
  final int submittedForApproval;
  final int underReview;
  final int approved;
  final int revisionRequested;
  final int rejected;
  final int completed;
  final int overdue;
  final int pending;
  final int facultiesYetToSubmit;

  LessonPlanStatsModel({
    required this.total,
    required this.drafts,
    required this.submittedForApproval,
    required this.underReview,
    required this.approved,
    required this.revisionRequested,
    required this.rejected,
    required this.completed,
    required this.overdue,
    required this.pending,
    required this.facultiesYetToSubmit,
  });

  factory LessonPlanStatsModel.fromJson(Map<String, dynamic> json) =>
      LessonPlanStatsModel(
        total: (json['total'] as num?)?.toInt() ?? 0,
        drafts: (json['drafts'] as num?)?.toInt() ?? 0,
        submittedForApproval: (json['submittedForApproval'] as num?)?.toInt() ?? 0,
        underReview: (json['underReview'] as num?)?.toInt() ?? 0,
        approved: (json['approved'] as num?)?.toInt() ?? 0,
        revisionRequested: (json['revisionRequested'] as num?)?.toInt() ?? 0,
        rejected: (json['rejected'] as num?)?.toInt() ?? 0,
        completed: (json['completed'] as num?)?.toInt() ?? 0,
        overdue: (json['overdue'] as num?)?.toInt() ?? 0,
        pending: (json['pending'] as num?)?.toInt() ?? 0,
        facultiesYetToSubmit: (json['facultiesYetToSubmit'] as num?)?.toInt() ?? 0,
      );
}

class LessonPlanListResponse {
  final List<LessonPlanModel> data;
  final int total;
  final int page;
  final int take;
  final int totalPages;
  final bool hasNext;

  LessonPlanListResponse({
    required this.data,
    required this.total,
    required this.page,
    required this.take,
    required this.totalPages,
    required this.hasNext,
  });

  factory LessonPlanListResponse.fromJson(Map<String, dynamic> json) =>
      LessonPlanListResponse(
        data: (json['data'] as List? ?? [])
            .map((e) => LessonPlanModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        total: (json['total'] as num?)?.toInt() ?? 0,
        page: (json['page'] as num?)?.toInt() ?? 1,
        take: (json['take'] as num?)?.toInt() ?? 20,
        totalPages: (json['totalPages'] as num?)?.toInt() ?? 0,
        hasNext: json['hasNext'] == true,
      );
}

@immutable
class CreateLessonPlanPayload {
  final String academicYearId;
  final String? termId;
  final String courseOfferingId;
  final String semesterId;
  final String subjectId;
  final String? batchDivision;
  final String? unit;
  final String? chapter;
  final String topic;
  final String? lessonTitle;
  final String? learningObjectives;
  final String? previousKnowledge;
  final String? teachingMethodology;
  final String? teachingAids;
  final String? learningMaterials;
  final String? classroomActivities;
  final String? studentActivities;
  final String? homework;
  final String? assessmentMethod;
  final String? expectedLearningOutcomes;
  final String plannedStartDate;
  final String plannedEndDate;
  final int? numberOfPeriods;
  final String? referenceMaterials;
  final List<LessonPlanObjectivePayload> objectives;
  final List<LessonPlanResourcePayload> resources;
  final List<LessonPlanActivityPayload> activities;
  final List<LessonPlanAssessmentPayload> assessments;

  CreateLessonPlanPayload({
    required this.academicYearId,
    this.termId,
    required this.courseOfferingId,
    required this.semesterId,
    required this.subjectId,
    this.batchDivision,
    this.unit,
    this.chapter,
    required this.topic,
    this.lessonTitle,
    this.learningObjectives,
    this.previousKnowledge,
    this.teachingMethodology,
    this.teachingAids,
    this.learningMaterials,
    this.classroomActivities,
    this.studentActivities,
    this.homework,
    this.assessmentMethod,
    this.expectedLearningOutcomes,
    required this.plannedStartDate,
    required this.plannedEndDate,
    this.numberOfPeriods,
    this.referenceMaterials,
    this.objectives = const [],
    this.resources = const [],
    this.activities = const [],
    this.assessments = const [],
  });

  Map<String, dynamic> toJson() => {
    'academicYearId': academicYearId,
    'termId': termId,
    'courseOfferingId': courseOfferingId,
    'semesterId': semesterId,
    'subjectId': subjectId,
    if (batchDivision != null) 'batchDivision': batchDivision,
    'unit': unit,
    'chapter': chapter,
    'topic': topic,
    'lessonTitle': lessonTitle,
    'learningObjectives': learningObjectives,
    'previousKnowledge': previousKnowledge,
    'teachingMethodology': teachingMethodology,
    'teachingAids': teachingAids,
    'learningMaterials': learningMaterials,
    'classroomActivities': classroomActivities,
    'studentActivities': studentActivities,
    'homework': homework,
    'assessmentMethod': assessmentMethod,
    'expectedLearningOutcomes': expectedLearningOutcomes,
    'plannedStartDate': plannedStartDate,
    'plannedEndDate': plannedEndDate,
    'numberOfPeriods': numberOfPeriods,
    'referenceMaterials': referenceMaterials,
    'objectives': objectives.map((e) => e.toJson()).toList(),
    'resources': resources.map((e) => e.toJson()).toList(),
    'activities': activities.map((e) => e.toJson()).toList(),
    'assessments': assessments.map((e) => e.toJson()).toList(),
  };
}

@immutable
class LessonPlanObjectivePayload {
  final String description;
  final int? order;

  LessonPlanObjectivePayload({required this.description, this.order});

  Map<String, dynamic> toJson() => {
    'description': description,
    'order': order,
  };
}

@immutable
class LessonPlanResourcePayload {
  final String title;
  final String? type;
  final String? url;

  LessonPlanResourcePayload({required this.title, this.type, this.url});

  Map<String, dynamic> toJson() => {
    'title': title,
    'type': type,
    'url': url,
  };
}

@immutable
class LessonPlanActivityPayload {
  final String title;
  final String? description;
  final int? order;

  LessonPlanActivityPayload({required this.title, this.description, this.order});

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'order': order,
  };
}

@immutable
class LessonPlanAssessmentPayload {
  final String? type;
  final String? description;
  final int? marks;

  LessonPlanAssessmentPayload({this.type, this.description, this.marks});

  Map<String, dynamic> toJson() => {
    'type': type,
    'description': description,
    'marks': marks,
  };
}

@immutable
class UpdateLessonPlanPayload extends CreateLessonPlanPayload {
  final String id;

  UpdateLessonPlanPayload({
    required this.id,
    required String academicYearId,
    String? termId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    String? batchDivision,
    String? unit,
    String? chapter,
    required String topic,
    String? lessonTitle,
    String? learningObjectives,
    String? previousKnowledge,
    String? teachingMethodology,
    String? teachingAids,
    String? learningMaterials,
    String? classroomActivities,
    String? studentActivities,
    String? homework,
    String? assessmentMethod,
    String? expectedLearningOutcomes,
    required String plannedStartDate,
    required String plannedEndDate,
    int? numberOfPeriods,
    String? referenceMaterials,
    List<LessonPlanObjectivePayload> objectives = const [],
    List<LessonPlanResourcePayload> resources = const [],
    List<LessonPlanActivityPayload> activities = const [],
    List<LessonPlanAssessmentPayload> assessments = const [],
  }) : super(
          academicYearId: academicYearId,
          termId: termId,
          courseOfferingId: courseOfferingId,
          semesterId: semesterId,
          subjectId: subjectId,
          batchDivision: batchDivision,
          unit: unit,
          chapter: chapter,
          topic: topic,
          lessonTitle: lessonTitle,
          learningObjectives: learningObjectives,
          previousKnowledge: previousKnowledge,
          teachingMethodology: teachingMethodology,
          teachingAids: teachingAids,
          learningMaterials: learningMaterials,
          classroomActivities: classroomActivities,
          studentActivities: studentActivities,
          homework: homework,
          assessmentMethod: assessmentMethod,
          expectedLearningOutcomes: expectedLearningOutcomes,
          plannedStartDate: plannedStartDate,
          plannedEndDate: plannedEndDate,
          numberOfPeriods: numberOfPeriods,
          referenceMaterials: referenceMaterials,
          objectives: objectives,
          resources: resources,
          activities: activities,
          assessments: assessments,
        );

  @override
  Map<String, dynamic> toJson() {
    final json = super.toJson();
    json['id'] = id;
    return json;
  }
}

@immutable
class ApproveLessonPlanPayload {
  final String status;
  final String? remarks;

  ApproveLessonPlanPayload({required this.status, this.remarks});

  Map<String, dynamic> toJson() => {
    'status': status,
    'remarks': remarks,
  };
}

@immutable
class LessonPlanProgressPayload {
  final String status;
  final String? teachingNotes;
  final String? studentUnderstanding;
  final String? learningDifficulties;
  final String? actualCompletionDate;

  LessonPlanProgressPayload({
    required this.status,
    this.teachingNotes,
    this.studentUnderstanding,
    this.learningDifficulties,
    this.actualCompletionDate,
  });

  Map<String, dynamic> toJson() => {
    'status': status,
    'teachingNotes': teachingNotes,
    'studentUnderstanding': studentUnderstanding,
    'learningDifficulties': learningDifficulties,
    'actualCompletionDate': actualCompletionDate,
  };
}

@immutable
class TeacherAssignmentOption {
  final String id;
  final String academicYearId;
  final String academicYearName;
  final String courseOfferingId;
  final String courseName;
  final String courseCode;
  final int yearOfStudy;
  final String semesterId;
  final String semesterName;
  final int semesterNumber;
  final String subjectId;
  final String subjectName;
  final String subjectCode;

  TeacherAssignmentOption({
    required this.id,
    required this.academicYearId,
    required this.academicYearName,
    required this.courseOfferingId,
    required this.courseName,
    required this.courseCode,
    required this.yearOfStudy,
    required this.semesterId,
    required this.semesterName,
    required this.semesterNumber,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
  });

  factory TeacherAssignmentOption.fromJson(Map<String, dynamic> json) {
    final co = json['courseOffering'] as Map<String, dynamic>;
    final ay = co['academicYear'] as Map<String, dynamic>;
    final c = co['course'] as Map<String, dynamic>;
    final s = json['semester'] as Map<String, dynamic>;
    final sub = json['subject'] as Map<String, dynamic>;
    return TeacherAssignmentOption(
      id: json['id'] as String,
      academicYearId: ay['id'] as String,
      academicYearName: ay['name'] as String,
      courseOfferingId: co['id'] as String,
      courseName: c['name'] as String,
      courseCode: c['code'] as String,
      yearOfStudy: (co['yearOfStudy'] as num?)?.toInt() ?? 0,
      semesterId: s['id'] as String,
      semesterName: s['name'] as String,
      semesterNumber: (s['semesterNumber'] as num?)?.toInt() ?? 0,
      subjectId: sub['id'] as String,
      subjectName: sub['name'] as String,
      subjectCode: sub['code'] as String,
    );
  }
}
