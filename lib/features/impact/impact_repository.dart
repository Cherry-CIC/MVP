import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/services/network/api_endpoints.dart';
import 'package:cherry_mvp/core/services/network/api_service.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';

abstract class IImpactRepository {
  Future<Result<ImpactSummary>> fetchMyImpact();

  Future<Result<ImpactSummary>> fetchUserImpact(String userId) =>
      throw UnimplementedError('fetchUserImpact is not implemented');

  Future<Result<bool>> updateMyImpactVisibility({
    required bool visibleOnProfile,
  }) => throw UnimplementedError('updateMyImpactVisibility is not implemented');
}

final class ImpactRepository implements IImpactRepository {
  static const String _errorMessage = 'Could not load your impact';
  static const String _publicErrorMessage = 'Could not load donation impact';

  final ApiService _apiService;

  ImpactRepository(this._apiService);

  @override
  Future<Result<ImpactSummary>> fetchMyImpact() async {
    return _fetchSummary(
      endpoint: ApiEndpoints.myImpact,
      errorMessage: _errorMessage,
    );
  }

  @override
  Future<Result<ImpactSummary>> fetchUserImpact(String userId) async {
    final trimmed = userId.trim();
    if (trimmed.isEmpty) {
      return Result.failure(_publicErrorMessage);
    }
    return _fetchSummary(
      endpoint: ApiEndpoints.publicUserImpact(trimmed),
      errorMessage: _publicErrorMessage,
    );
  }

  @override
  Future<Result<bool>> updateMyImpactVisibility({
    required bool visibleOnProfile,
  }) async {
    try {
      final result = await _apiService.patch<dynamic>(
        ApiEndpoints.myImpactVisibility,
        data: {'visibleOnProfile': visibleOnProfile},
      );
      if (!result.isSuccess || result.value == null) {
        return Result.failure(AppStrings.impactVisibilityUpdateError);
      }

      final response = result.value;
      if (response is! Map || response['success'] == false) {
        return Result.failure(AppStrings.impactVisibilityUpdateError);
      }

      final data = response['data'];
      if (data is Map && data['visibleOnProfile'] is bool) {
        return Result.success(data['visibleOnProfile'] as bool);
      }

      return Result.success(visibleOnProfile);
    } catch (_) {
      return Result.failure(AppStrings.impactVisibilityUpdateError);
    }
  }

  Future<Result<ImpactSummary>> _fetchSummary({
    required String endpoint,
    required String errorMessage,
  }) async {
    try {
      final result = await _apiService.get<dynamic>(endpoint);
      if (!result.isSuccess || result.value == null) {
        return Result.failure(errorMessage, statusCode: result.statusCode);
      }

      final summary = ImpactSummary.tryFromResponse(result.value);
      if (summary == null) {
        return Result.failure(errorMessage, statusCode: result.statusCode);
      }

      return Result.success(summary, statusCode: result.statusCode);
    } catch (_) {
      return Result.failure(errorMessage);
    }
  }
}
