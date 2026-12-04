import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';

abstract class IImpactRepository {
  Future<Result<ImpactSummary>> fetchMyImpact();
}

final class ImpactRepository implements IImpactRepository {
  static const String _errorMessage = 'Could not load your impact';

  final ApiService _apiService;

  ImpactRepository(this._apiService);

  @override
  Future<Result<ImpactSummary>> fetchMyImpact() async {
    try {
      final result = await _apiService.get<dynamic>(ApiEndpoints.myImpact);
      if (!result.isSuccess || result.value == null) {
        return Result.failure(_errorMessage);
      }

      final summary = ImpactSummary.tryFromResponse(result.value);
      if (summary == null) {
        return Result.failure(_errorMessage);
      }

      return Result.success(summary);
    } catch (_) {
      return Result.failure(_errorMessage);
    }
  }
}