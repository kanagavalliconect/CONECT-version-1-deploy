import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

class OverviewStats {
  final int totalColleges;
  final int activeColleges;
  final int pendingColleges;
  final int suspendedColleges;
  final int totalAdmins;
  final int totalRevenue;
  final int paidTransactions;
  OverviewStats({
    required this.totalColleges,
    required this.activeColleges,
    required this.pendingColleges,
    required this.suspendedColleges,
    required this.totalAdmins,
    required this.totalRevenue,
    required this.paidTransactions,
  });
  factory OverviewStats.fromJson(Map<String, dynamic> json) =>
      OverviewStats(
        totalColleges: (json['totalColleges'] as num?)?.toInt() ?? 0,
        activeColleges: (json['activeColleges'] as num?)?.toInt() ?? 0,
        pendingColleges: (json['pendingColleges'] as num?)?.toInt() ?? 0,
        suspendedColleges:
            (json['suspendedColleges'] as num?)?.toInt() ?? 0,
        totalAdmins: (json['totalAdmins'] as num?)?.toInt() ?? 0,
        totalRevenue: (json['totalRevenue'] as num?)?.toInt() ?? 0,
        paidTransactions:
            (json['paidTransactions'] as num?)?.toInt() ?? 0,
      );
}

class RevenueByPlan {
  final String plan;
  final int count;
  final int amount;
  RevenueByPlan({
    required this.plan,
    required this.count,
    required this.amount,
  });
  factory RevenueByPlan.fromJson(Map<String, dynamic> json) =>
      RevenueByPlan(
        plan: json['plan']?.toString() ?? '',
        count: (json['count'] as num?)?.toInt() ?? 0,
        amount: (json['amount'] as num?)?.toInt() ?? 0,
      );
}

class GrowthPoint {
  final String month;
  final int count;
  GrowthPoint({required this.month, required this.count});
  factory GrowthPoint.fromJson(Map<String, dynamic> json) =>
      GrowthPoint(
        month: json['month']?.toString() ?? '',
        count: (json['count'] as num?)?.toInt() ?? 0,
      );
}

class ModuleAdoption {
  final String module;
  final int enabledCount;
  final int percent;
  ModuleAdoption({
    required this.module,
    required this.enabledCount,
    required this.percent,
  });
  factory ModuleAdoption.fromJson(Map<String, dynamic> json) =>
      ModuleAdoption(
        module: json['module']?.toString() ?? '',
        enabledCount: (json['enabledCount'] as num?)?.toInt() ?? 0,
        percent: (json['percent'] as num?)?.toInt() ?? 0,
      );
}

class TopCollege {
  final String id;
  final String name;
  final String code;
  final String? city;
  final String? state;
  final String status;
  final String subscriptionPlan;
  final int studentCount;
  final int modulesEnabled;
  TopCollege({
    required this.id,
    required this.name,
    required this.code,
    this.city,
    this.state,
    required this.status,
    required this.subscriptionPlan,
    required this.studentCount,
    required this.modulesEnabled,
  });
  factory TopCollege.fromJson(Map<String, dynamic> json) => TopCollege(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        code: json['code']?.toString() ?? '',
        city: json['city']?.toString(),
        state: json['state']?.toString(),
        status: json['status']?.toString() ?? 'ACTIVE',
        subscriptionPlan:
            json['subscriptionPlan']?.toString() ?? 'Basic',
        studentCount: (json['studentCount'] as num?)?.toInt() ?? 0,
        modulesEnabled:
            (json['modulesEnabled'] as num?)?.toInt() ?? 0,
      );
}

class RecentRegistration {
  final String id;
  final String name;
  final String code;
  final String? city;
  final String status;
  final String subscriptionPlan;
  final DateTime createdAt;
  RecentRegistration({
    required this.id,
    required this.name,
    required this.code,
    this.city,
    required this.status,
    required this.subscriptionPlan,
    required this.createdAt,
  });
  factory RecentRegistration.fromJson(Map<String, dynamic> json) =>
      RecentRegistration(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        code: json['code']?.toString() ?? '',
        city: json['city']?.toString(),
        status: json['status']?.toString() ?? 'PENDING',
        subscriptionPlan:
            json['subscriptionPlan']?.toString() ?? 'Basic',
        createdAt: DateTime.parse(json['createdAt'].toString()),
      );
}

final overviewStatsProvider =
    FutureProvider.autoDispose<OverviewStats>((ref) async {
  final res =
      await DioClient.instance.client.get('/colleges/analytics/overview');
  return OverviewStats.fromJson(res.data as Map<String, dynamic>);
});

final revenueByPlanProvider =
    FutureProvider.autoDispose<List<RevenueByPlan>>((ref) async {
  try {
    final res =
        await DioClient.instance.client.get('/colleges/analytics/revenue');
    final raw = (res.data as List?) ?? [];
    return raw
        .map((e) => RevenueByPlan.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return <RevenueByPlan>[];
  }
});

final growthByMonthProvider =
    FutureProvider.autoDispose<List<GrowthPoint>>((ref) async {
  try {
    final res =
        await DioClient.instance.client.get('/colleges/analytics/growth');
    final raw = (res.data as List?) ?? [];
    return raw
        .map((e) => GrowthPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return <GrowthPoint>[];
  }
});

final moduleAdoptionProvider =
    FutureProvider.autoDispose<List<ModuleAdoption>>((ref) async {
  try {
    final res =
        await DioClient.instance.client.get('/colleges/analytics/modules');
    final raw = (res.data as List?) ?? [];
    return raw
        .map((e) => ModuleAdoption.fromJson(e as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return <ModuleAdoption>[];
  }
});

final topSchoolsProvider =
    FutureProvider.autoDispose<List<TopCollege>>((ref) async {
  final res = await DioClient.instance.client
      .get('/colleges/analytics/top-colleges');
  final raw = (res.data as List?) ?? [];
  return raw
      .map((e) => TopCollege.fromJson(e as Map<String, dynamic>))
      .toList();
});

final collegesListProvider =
    FutureProvider.autoDispose<List<TopCollege>>((ref) async {
  final res = await DioClient.instance.client.get('/colleges');
  final raw = (res.data as List?) ?? [];
  return raw
      .map((e) => TopCollege.fromJson(e as Map<String, dynamic>))
      .toList();
});

final recentRegistrationsProvider =
    FutureProvider.autoDispose<List<RecentRegistration>>((ref) async {
  final res =
      await DioClient.instance.client.get('/colleges/analytics/recent');
  final raw = (res.data as List?) ?? [];
  return raw
      .map((e) =>
          RecentRegistration.fromJson(e as Map<String, dynamic>))
      .toList();
});

// ─── REAL TRENDS ───
class TrendData {
  final int schools;
  final int revenue;
  final int users;
  TrendData({
    required this.schools,
    required this.revenue,
    required this.users,
  });
  factory TrendData.fromJson(Map<String, dynamic> json) => TrendData(
        schools: (json['schools'] as num?)?.toInt() ?? 0,
        revenue: (json['revenue'] as num?)?.toInt() ?? 0,
        users: (json['users'] as num?)?.toInt() ?? 0,
      );

  String format(int value) {
    if (value == 0) return '0%';
    return value > 0 ? '+$value%' : '$value%';
  }
}

// ─── WEEKLY INSIGHTS ───
class BestPlan {
  final String plan;
  final int amount;
  final String label;
  BestPlan({required this.plan, required this.amount, required this.label});
  factory BestPlan.fromJson(Map<String, dynamic> json) => BestPlan(
        plan: json['plan']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        label: json['label']?.toString() ?? '',
      );
}

class TopModule {
  final String module;
  final int percent;
  final String label;
  TopModule({required this.module, required this.percent, required this.label});
  factory TopModule.fromJson(Map<String, dynamic> json) => TopModule(
        module: json['module']?.toString() ?? '',
        percent: (json['percent'] as num?)?.toInt() ?? 0,
        label: json['label']?.toString() ?? '',
      );
}

class FastestCollege {
  final String name;
  final int newUsers;
  FastestCollege({required this.name, required this.newUsers});
  factory FastestCollege.fromJson(Map<String, dynamic> json) => FastestCollege(
        name: json['name']?.toString() ?? '',
        newUsers: (json['newUsers'] as num?)?.toInt() ?? 0,
      );
}

class WeeklyInsights {
  final BestPlan? bestPlan;
  final TopModule? topModule;
  final FastestCollege? fastestCollege;
  WeeklyInsights({
    this.bestPlan,
    this.topModule,
    this.fastestCollege,
  });
  factory WeeklyInsights.fromJson(Map<String, dynamic> json) => WeeklyInsights(
        bestPlan: json['bestPlan'] != null
            ? BestPlan.fromJson(json['bestPlan'] as Map<String, dynamic>)
            : null,
        topModule: json['topModule'] != null
            ? TopModule.fromJson(json['topModule'] as Map<String, dynamic>)
            : null,
        fastestCollege: json['fastestCollege'] != null
            ? FastestCollege.fromJson(
                json['fastestCollege'] as Map<String, dynamic>)
            : null,
      );
}

final realTrendsProvider =
    FutureProvider.autoDispose<TrendData>((ref) async {
  try {
    final res =
        await DioClient.instance.client.get('/colleges/analytics/trends');
    return TrendData.fromJson(res.data as Map<String, dynamic>);
  } catch (_) {
    return TrendData(schools: 0, revenue: 0, users: 0);
  }
});

final weeklyInsightsProvider =
    FutureProvider.autoDispose<WeeklyInsights>((ref) async {
  try {
    final res = await DioClient.instance.client
        .get('/colleges/analytics/weekly-insights');
    return WeeklyInsights.fromJson(res.data as Map<String, dynamic>);
  } catch (_) {
    return WeeklyInsights();
  }
});