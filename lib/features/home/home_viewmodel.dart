import 'dart:async';

import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/features/categories/catalogue_filter.dart';
import 'package:cherry_mvp/features/categories/listing_choice.dart';
import 'package:cherry_mvp/features/categories/sizes.dart';

import 'package:cherry_mvp/core/services/safe_log.dart';
import 'package:cherry_mvp/features/home/home_repository.dart';
import 'package:cherry_mvp/features/products/blocked_users.dart';
import 'package:cherry_mvp/features/products/deleted_listings.dart';
import 'package:cherry_mvp/features/search/recent_searches_store.dart';
import 'package:cherry_mvp/core/models/model.dart';
import 'package:cherry_mvp/core/utils/utils.dart';
import 'package:flutter/cupertino.dart';

class HomeViewModel extends ChangeNotifier {
  static const int defaultPageSize = 20;
  static const int maxAutoAdvanceEmptyPages = 4;
  static const Duration searchDebounceDuration = Duration(milliseconds: 400);
  static const Duration loadMoreRetryBackoff = Duration(seconds: 3);
  static const Duration feedRestartCooldown = Duration(minutes: 1);
  static const String _loadMoreFailureMessage = 'Could not load more items. Please try again.';

  final IHomeRepository homeRepository;
  final void Function(Iterable<Product>) Function()? beginProductLoad;
  final DeletedListings? deletedListings;
  final BlockedUsers? blockedUsers;
  final RecentSearchesStore _recentSearchesStore;

  HomeViewModel({
    required this.homeRepository,
    this.beginProductLoad,
    this.deletedListings,
    this.blockedUsers,
    RecentSearchesStore? recentSearchesStore,
  }) : _recentSearchesStore = recentSearchesStore ?? RecentSearchesStore.inMemory() {
    _recentSearches = _recentSearchesStore.load();
    deletedListings?.addListener(_removeHiddenProducts);
    blockedUsers?.addListener(_removeHiddenProducts);
  }

  // Private variables
  Status _status = Status.uninitialized;
  Status _searchStatus = Status.uninitialized;
  List<Product> _homeProducts = [];
  List<Product> _searchProducts = [];
  List<String> _recentSearches = const [];
  int _recentSearchesGeneration = 0;
  String? _nextCursor;
  String? _searchNextCursor;
  bool _hasMore = false;
  bool _searchHasMore = false;
  bool _isLoadingMore = false;
  bool _isLoadingMoreSearch = false;
  bool _isRefreshing = false;
  Category? _homeCategory;
  CatalogueFilter _homeFilters = const CatalogueFilter();
  CatalogueFilter get homeFilters => _homeFilters;
  String _searchText = '';
  String _searchQuery = '';
  Category? _searchCategory;
  ListingChoice? _choice;
  CatalogueFilter _filters = const CatalogueFilter();

  ListingChoice? get choice => _choice;
  CatalogueFilter get filters => _filters;
  String? _homeLoadMoreError;
  String? _searchLoadMoreError;
  Timer? _searchDebounce;
  DateTime? _homeLoadMoreRetryAt;
  DateTime? _lastFeedRestartAt;
  // Paging of the cards on screen, saved while a first-page refresh runs, so a failed refresh can put
  // it back. Only the first of overlapping refreshes saves it, because later ones see the cleared values.
  ({String? cursor, bool hasMore})? _pagingBeforeRefresh;
  int _homeRequestSequence = 0;
  int _searchRequestSequence = 0;
  bool _disposed = false;

  // Public getters
  Status get status => _status;
  List<Product> get products => _homeProducts;
  List<Product> get searchProducts => _searchProducts;
  List<String> get recentSearches => _recentSearches;
  String? get nextCursor => _nextCursor;
  String? get searchNextCursor => _searchNextCursor;
  bool get hasMore => _hasMore;
  bool get searchHasMore => _searchHasMore;
  bool get isLoadingMore => _isLoadingMore;
  bool get isLoadingMoreSearch => _isLoadingMoreSearch;
  bool get isRefreshing => _isRefreshing;
  Category? get homeCategory => _homeCategory;
  String get searchText => _searchText;
  String get searchQuery => _searchQuery;
  Status get searchStatus => _searchStatus;
  Category? get searchCategory => _searchCategory;
  String? get homeLoadMoreError => _homeLoadMoreError;
  String? get searchLoadMoreError => _searchLoadMoreError;
  bool get hasActiveSearch => _searchText.isNotEmpty || _searchCategory != null || _filters.active;
  bool get isSearchLoading => _searchStatus.type == StatusType.loading;
  bool get isSearchEmpty =>
      hasActiveSearch && _searchStatus.type == StatusType.success && _searchProducts.isEmpty && !_searchHasMore;

  Future<void> selectHomeCategory(Category? category) async {
    if (_disposed || category?.id == _homeCategory?.id) return;
    if (_homeFilters.active) {
      final choice = category == null ? null : ListingChoice(category);
      final limited = const {'TEXTILES', 'WORN'}.contains(_homeFilters.quality);
      _homeFilters = CatalogueFilter(
        minimum: _homeFilters.minimum,
        maximum: _homeFilters.maximum,
        charityId: _homeFilters.charityId,
        quality: limited && choice != null && !choice.clothing ? null : _homeFilters.quality,
        // Printed sizes can mean different things across departments.
        size: choice == null || (_homeCategory == null && homeSizeOptions(choice).contains(_homeFilters.size))
            ? _homeFilters.size
            : null,
      );
    }
    _homeCategory = category;
    await _fetchHomeFirstPage(clearProducts: true);
  }

  Future<void> applyHomeFilters(CatalogueFilter filters) async {
    if (_disposed || (!_homeFilters.active && !filters.active)) return;
    _homeFilters = filters;
    await _fetchHomeFirstPage(clearProducts: true);
  }

  Future<Result<ProductPage>> _homePage([String? cursor]) {
    final repo = homeRepository;
    final category = _homeCategory;
    if (_homeFilters.active && repo is CatalogueSearch) {
      return (repo as CatalogueSearch).searchCatalogue(
        choice: category == null ? null : ListingChoice(category),
        filters: _homeFilters,
        query: '',
        cursor: cursor,
      );
    }
    return repo.fetchProducts(limit: defaultPageSize, cursor: cursor, categoryId: category?.id);
  }

  void loadRecentSearches() {
    if (_disposed) return;
    _recentSearchesGeneration++;
    final loaded = _recentSearchesStore.load();
    if (_recentSearches.length == loaded.length &&
        _recentSearches.indexed.every((e) => loaded[e.$1] == e.$2)) {
      return;
    }
    _recentSearches = loaded;
    notifyListeners();
  }

  Future<void> recordRecentSearch(String query) async {
    if (_disposed) return;
    final normalized = RecentSearchesStore.normalize(query);
    if (normalized.isEmpty) return;
    final generation = ++_recentSearchesGeneration;
    _recentSearches = List<String>.unmodifiable(
      <String>[
        normalized,
        ..._recentSearches.where((entry) => entry.toLowerCase() != normalized.toLowerCase()),
      ].take(RecentSearchesStore.maxEntries),
    );
    notifyListeners();
    final persisted = await _recentSearchesStore.add(normalized);
    if (!_disposed && generation == _recentSearchesGeneration) {
      _recentSearches = persisted;
      notifyListeners();
    }
  }

  Future<void> removeRecentSearch(String query) async {
    if (_disposed) return;
    final normalized = RecentSearchesStore.normalize(query).toLowerCase();
    final generation = ++_recentSearchesGeneration;
    _recentSearches = List<String>.unmodifiable(
      _recentSearches.where((entry) => entry.toLowerCase() != normalized),
    );
    notifyListeners();
    final persisted = await _recentSearchesStore.remove(query);
    if (!_disposed && generation == _recentSearchesGeneration) {
      _recentSearches = persisted;
      notifyListeners();
    }
  }

  Future<void> clearRecentSearches() async {
    if (_disposed) return;
    _recentSearchesGeneration++;
    _recentSearches = const [];
    notifyListeners();
    await _recentSearchesStore.clear();
  }

  Future<void> submitSearch(String query) async {
    if (_disposed) return;
    final normalized = RecentSearchesStore.normalize(query);
    _searchText = normalized;
    _prepareSearch();
    if (normalized.isNotEmpty) {
      unawaited(recordRecentSearch(normalized));
    }
    if (hasActiveSearch) {
      await _runSearch(normalized);
    }
  }

  Future<void> fetchProducts({bool forceRefresh = false}) async {
    if (_disposed) return;
    if (!forceRefresh && _homeProducts.isNotEmpty && _status.type == StatusType.success) {
      return;
    }

    await _fetchHomeFirstPage(clearProducts: _homeProducts.isEmpty || forceRefresh);
  }

  Future<void> refreshProducts() async {
    await _fetchHomeFirstPage(clearProducts: false);
  }

  /// Recheck both visible feeds while retaining surviving home cards on failure.
  Future<void> refreshAfterListingDeletion() async {
    if (_disposed) return;
    _searchDebounce?.cancel();
    final query = _searchText;
    await Future.wait([
      refreshProducts(),
      if (hasActiveSearch) _runSearch(query),
    ]);
  }

  /// Discard pre-edit cards and requests before loading the latest listing data.
  Future<void> refreshAfterListingEdit() async {
    if (_disposed) return;
    _searchDebounce?.cancel();
    final query = _searchText;
    _searchRequestSequence++;
    _searchProducts = const [];
    _searchNextCursor = null;
    _searchHasMore = false;
    _isLoadingMoreSearch = false;
    _searchQuery = query;
    _searchStatus = hasActiveSearch ? Status.loading : Status.uninitialized;
    _searchLoadMoreError = null;
    _isRefreshing = false;

    await Future.wait([
      _fetchHomeFirstPage(clearProducts: true),
      if (hasActiveSearch) _runSearch(query),
    ]);
  }

  void updateSearchText(String query) {
    if (_disposed) return;
    final normalizedQuery = query.trim();
    if (normalizedQuery == _searchText) return;
    _searchText = normalizedQuery;
    _prepareSearch();
    if (!hasActiveSearch) return;

    _searchDebounce = Timer(searchDebounceDuration, () {
      _runSearch(normalizedQuery);
    });
  }

  Future<void> selectSearchCategory(Category? category) async {
    if (_disposed || (category?.id == _searchCategory?.id && _choice == null)) return;
    _searchCategory = category;
    _choice = null;
    _filters = const CatalogueFilter();
    _prepareSearch();
    if (hasActiveSearch) await _runSearch(_searchText);
  }

  Future<void> selectChoice(ListingChoice? choice, {CatalogueFilter filters = const CatalogueFilter()}) async {
    if (_disposed) return;
    _choice = choice;
    _searchCategory = choice?.parent;
    _filters = filters;
    _prepareSearch();
    if (hasActiveSearch) await _runSearch(_searchText);
  }

  bool get _catalogueSearch =>
      _choice != null ||
      _filters.active ||
      (FeatureFlags.listingCategories &&
          _searchCategory == null &&
          RegExp(r'^(sci[- ]?fi|science fiction)$', caseSensitive: false).hasMatch(_searchText));

  // Plain parent pages keep the existing manual retry behaviour. Refined
  // pages may have no matches before the next cursor.
  bool get _autoAdvanceSearch =>
      _catalogueSearch && (_choice?.path.isNotEmpty == true || _filters.active || _searchText.isNotEmpty);

  Future<Result<ProductPage>> _searchPage(String query, String? categoryId, [String? cursor]) {
    final repo = homeRepository;
    if (_catalogueSearch && repo is CatalogueSearch) {
      return (repo as CatalogueSearch).searchCatalogue(
        choice: _choice,
        filters: _filters,
        query: query,
        cursor: cursor,
      );
    }
    return repo.fetchProducts(limit: defaultPageSize, cursor: cursor, search: query, categoryId: categoryId);
  }

  Future<void> retrySearch() async {
    if (_disposed || !hasActiveSearch) return;
    await _runSearch(_searchText);
  }

  void clearSearch() {
    if (_disposed) return;
    _searchText = '';
    _searchCategory = null;
    _choice = null;
    _filters = const CatalogueFilter();
    _prepareSearch();
  }

  // Invalidate previous requests immediately, including during the typing delay.
  void _prepareSearch() {
    _searchDebounce?.cancel();
    _searchRequestSequence++;
    _searchQuery = _searchText;
    _searchProducts = const [];
    _searchNextCursor = null;
    _searchHasMore = false;
    _isLoadingMoreSearch = false;
    _searchLoadMoreError = null;
    _searchStatus = hasActiveSearch ? Status.loading : Status.uninitialized;
    notifyListeners();
  }

  void clearForAccountChange() {
    if (_disposed) return;
    _searchDebounce?.cancel();
    _homeRequestSequence++;
    _searchRequestSequence++;
    _homeProducts = const [];
    _searchProducts = const [];
    _nextCursor = null;
    _searchNextCursor = null;
    _hasMore = false;
    _searchHasMore = false;
    _isLoadingMore = false;
    _isLoadingMoreSearch = false;
    _isRefreshing = false;
    _homeCategory = null;
    _homeFilters = const CatalogueFilter();
    _searchText = '';
    _searchQuery = '';
    _searchCategory = null;
    _choice = null;
    _filters = const CatalogueFilter();
    _homeLoadMoreError = null;
    _searchLoadMoreError = null;
    _homeLoadMoreRetryAt = null;
    _lastFeedRestartAt = null;
    _pagingBeforeRefresh = null;
    _status = Status.uninitialized;
    _searchStatus = Status.uninitialized;
    _recentSearchesGeneration++;
    _recentSearches = _recentSearchesStore.load();
    notifyListeners();
  }

  Future<void> loadMoreProducts({bool ignoreBackoff = false}) async {
    if (_disposed || _isLoadingMore || !_hasMore || _nextCursor == null) {
      return;
    }

    final retryAt = _homeLoadMoreRetryAt;
    if (!ignoreBackoff && retryAt != null && DateTime.now().isBefore(retryAt)) {
      return;
    }

    final requestId = _homeRequestSequence;
    final initialCursor = _nextCursor!;
    final existingIds = _homeProducts.map((product) => product.id).toSet();
    _isLoadingMore = true;
    _homeLoadMoreError = null;
    notifyListeners();

    final onProductsLoaded = beginProductLoad?.call();
    final walk = await _walkFilteredPages(
      initialCursor: initialCursor,
      seenIds: existingIds,
      maxPages: maxAutoAdvanceEmptyPages + 1,
      fetchPage: _homePage,
      isCurrent: () => !_disposed && requestId == _homeRequestSequence,
    );
    if (walk.aborted) {
      return;
    }

    if (walk.failed && walk.products.isEmpty && walk.errorCode == HomeRepository.recommendedFeedExpiredCode) {
      await _restartExpiredFeed();
      return;
    }

    _nextCursor = walk.nextCursor;
    _hasMore = walk.hasMore;

    if (walk.failed) {
      if (walk.products.isEmpty) {
        _homeLoadMoreError = _loadMoreFailureMessage;
        _homeLoadMoreRetryAt = DateTime.now().add(loadMoreRetryBackoff);
        SafeLog.event(
          AppLogEvent.homeProductsLoadFailed,
          level: walk.threw ? SafeLogLevel.severe : SafeLogLevel.warning,
        );
      }
    } else {
      _homeLoadMoreRetryAt = null;
    }

    if (walk.products.isNotEmpty) {
      _homeProducts = [..._homeProducts, ...walk.products];
      onProductsLoaded?.call(walk.products);
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  /// The recommended feed's bookmark expired (after about an hour) or is invalid: start a new feed
  /// from page one, like a pull-to-refresh, so the cards stay if that fails (paging then stops until a
  /// pull-to-refresh). If that already happened in the last minute, stop paging instead, so a broken
  /// feed cannot loop.
  Future<void> _restartExpiredFeed() async {
    _isLoadingMore = false;
    final now = DateTime.now();
    final lastRestart = _lastFeedRestartAt;
    if (lastRestart == null || now.difference(lastRestart) >= feedRestartCooldown) {
      _lastFeedRestartAt = now;
      SafeLog.event(AppLogEvent.homeRecommendedFeedRestarted);
      // Drop the expired cursor first, so a failed restart stops paging instead of retrying it.
      _nextCursor = null;
      _hasMore = false;
      await _fetchHomeFirstPage(clearProducts: false);
      return;
    }

    SafeLog.event(
      AppLogEvent.homeProductsLoadFailed,
      level: SafeLogLevel.warning,
    );
    _nextCursor = null;
    _hasMore = false;
    notifyListeners();
  }

  Future<void> loadMoreSearchProducts() async {
    if (_disposed || _isLoadingMoreSearch || !_searchHasMore || _searchNextCursor == null || !hasActiveSearch) {
      return;
    }

    final requestId = _searchRequestSequence;
    final query = _searchQuery;
    final categoryId = _searchCategory?.id;
    final initialCursor = _searchNextCursor!;
    final existingIds = _searchProducts.map((product) => product.id).toSet();
    _isLoadingMoreSearch = true;
    _searchLoadMoreError = null;
    notifyListeners();

    final onProductsLoaded = beginProductLoad?.call();
    final walk = await _walkFilteredPages(
      initialCursor: initialCursor,
      seenIds: existingIds,
      maxPages: maxAutoAdvanceEmptyPages + 1,
      fetchPage: (cursor) => _searchPage(query, categoryId, cursor),
      skipEmpty: _autoAdvanceSearch,
      isCurrent: () => !_disposed && requestId == _searchRequestSequence,
    );
    if (walk.aborted) {
      return;
    }

    _searchNextCursor = walk.nextCursor;
    _searchHasMore = walk.hasMore;

    if (walk.failed && walk.products.isEmpty) {
      _searchLoadMoreError = _loadMoreFailureMessage;
      SafeLog.event(
        AppLogEvent.homeSearchFailed,
        level: walk.threw ? SafeLogLevel.severe : SafeLogLevel.warning,
      );
    }

    if (walk.products.isNotEmpty) {
      _searchProducts = [..._searchProducts, ...walk.products];
      onProductsLoaded?.call(walk.products);
    }

    _isLoadingMoreSearch = false;
    notifyListeners();
  }

  Future<void> _fetchHomeFirstPage({required bool clearProducts}) async {
    if (_disposed) return;
    final requestId = ++_homeRequestSequence;
    _isLoadingMore = false;
    if (clearProducts) {
      _homeProducts = const [];
      _status = Status.loading;
    } else if (_homeProducts.isEmpty) {
      _status = Status.loading;
    } else {
      _isRefreshing = true;
    }
    // Kept so a failed refresh that keeps the cards can still load more of the current feed.
    _pagingBeforeRefresh = clearProducts ? null : (_pagingBeforeRefresh ?? (cursor: _nextCursor, hasMore: _hasMore));
    _nextCursor = null;
    _hasMore = false;
    _homeLoadMoreError = null;
    _homeLoadMoreRetryAt = null;
    notifyListeners();

    try {
      final onProductsLoaded = beginProductLoad?.call();
      final blockedHydration = blockedUsers?.ensureHydrated(forceRefresh: !clearProducts);
      final result = await _homePage();
      if (blockedHydration != null) {
        await blockedHydration;
      }

      if (_disposed || requestId != _homeRequestSequence) {
        return;
      }

      if (result.isSuccess && result.value != null) {
        final page = result.value!;
        final filteredByBlocked = _containsBlockedSeller(page.products);
        final seenIds = <String>{};
        final visible = <Product>[
          for (final product in _visibleProducts(page.products))
            if (seenIds.add(product.id)) product,
        ];
        final normalized = _normalizePagination(
          nextCursor: page.nextCursor,
          hasMore: page.hasMore,
        );
        var cursor = normalized.cursor;
        var hasMore = normalized.hasMore;

        if (visible.isEmpty && (filteredByBlocked || _homeFilters.active) && hasMore && cursor != null) {
          final walk = await _walkFilteredPages(
            initialCursor: cursor,
            seenIds: seenIds,
            maxPages: maxAutoAdvanceEmptyPages,
            fetchPage: _homePage,
            isCurrent: () => !_disposed && requestId == _homeRequestSequence,
          );
          if (walk.aborted) {
            return;
          }
          visible.addAll(walk.products);
          cursor = walk.nextCursor;
          hasMore = walk.hasMore;
          if (walk.failed && visible.isEmpty) {
            _homeLoadMoreError = _loadMoreFailureMessage;
            _homeLoadMoreRetryAt = DateTime.now().add(loadMoreRetryBackoff);
            SafeLog.event(
              AppLogEvent.homeProductsLoadFailed,
              level: walk.threw ? SafeLogLevel.severe : SafeLogLevel.warning,
            );
          }
        }

        _homeProducts = List.unmodifiable(visible);
        onProductsLoaded?.call(_homeProducts);
        _nextCursor = cursor;
        _hasMore = hasMore;
        _pagingBeforeRefresh = null;
        _status = Status.success;
      } else {
        SafeLog.event(
          AppLogEvent.homeProductsLoadFailed,
          level: SafeLogLevel.warning,
        );
        _restorePagingAfterFailedRefresh();
        if (_homeProducts.isEmpty) {
          _status = Status.failure(result.error ?? 'Failed to load products');
        } else {
          _status = Status.success;
        }
      }
    } catch (_) {
      if (_disposed || requestId != _homeRequestSequence) {
        return;
      }
      SafeLog.event(
        AppLogEvent.homeProductsLoadFailed,
        level: SafeLogLevel.severe,
      );
      _restorePagingAfterFailedRefresh();
      if (_homeProducts.isEmpty) {
        _status = Status.failure('Failed to load products');
      } else {
        _status = Status.success;
      }
    }

    if (_disposed || requestId != _homeRequestSequence) {
      return;
    }
    _isRefreshing = false;
    notifyListeners();
  }

  void _restorePagingAfterFailedRefresh() {
    final saved = _pagingBeforeRefresh;
    _pagingBeforeRefresh = null;
    if (saved == null || _homeProducts.isEmpty) return;
    _nextCursor = saved.cursor;
    _hasMore = saved.hasMore;
  }

  Future<void> _runSearch(String query) async {
    if (_disposed || query != _searchText || !hasActiveSearch) return;

    _prepareSearch();
    final requestId = _searchRequestSequence;
    final categoryId = _searchCategory?.id;

    try {
      final onProductsLoaded = beginProductLoad?.call();
      final blockedHydration = blockedUsers?.ensureHydrated();
      final result = await _searchPage(query, categoryId);
      if (blockedHydration != null) {
        await blockedHydration;
      }

      if (_disposed || requestId != _searchRequestSequence || query != _searchText) {
        return;
      }

      if (result.isSuccess && result.value != null) {
        final page = result.value!;
        final filteredByBlocked = _containsBlockedSeller(page.products);
        final seenIds = <String>{};
        final visible = <Product>[
          for (final product in _visibleProducts(page.products))
            if (seenIds.add(product.id)) product,
        ];
        final normalized = _normalizePagination(
          nextCursor: page.nextCursor,
          hasMore: page.hasMore,
        );
        var cursor = normalized.cursor;
        var hasMore = normalized.hasMore;

        if (visible.isEmpty && (filteredByBlocked || _autoAdvanceSearch) && hasMore && cursor != null) {
          final walk = await _walkFilteredPages(
            initialCursor: cursor,
            seenIds: seenIds,
            maxPages: maxAutoAdvanceEmptyPages,
            fetchPage: (nextCursor) => _searchPage(query, categoryId, nextCursor),
            skipEmpty: _autoAdvanceSearch,
            isCurrent: () => !_disposed && requestId == _searchRequestSequence && query == _searchText,
          );
          if (walk.aborted) {
            return;
          }
          visible.addAll(walk.products);
          cursor = walk.nextCursor;
          hasMore = walk.hasMore;
          if (walk.failed && visible.isEmpty) {
            _searchLoadMoreError = _loadMoreFailureMessage;
            SafeLog.event(
              AppLogEvent.homeSearchFailed,
              level: walk.threw ? SafeLogLevel.severe : SafeLogLevel.warning,
            );
          }
        }

        _searchProducts = List.unmodifiable(visible);
        onProductsLoaded?.call(_searchProducts);
        _searchNextCursor = cursor;
        _searchHasMore = hasMore;
        _searchStatus = Status.success;
      } else {
        SafeLog.event(
          AppLogEvent.homeSearchFailed,
          level: SafeLogLevel.warning,
        );
        _searchProducts = const [];
        _searchStatus = Status.failure(result.error ?? 'Failed to search products');
      }
    } catch (_) {
      if (_disposed || requestId != _searchRequestSequence || query != _searchText) {
        return;
      }
      SafeLog.event(
        AppLogEvent.homeSearchFailed,
        level: SafeLogLevel.severe,
      );
      _searchProducts = const [];
      _searchStatus = Status.failure('Failed to search products');
    }

    if (_disposed || requestId != _searchRequestSequence || query != _searchText) {
      return;
    }
    notifyListeners();
  }

  ({String? cursor, bool hasMore}) _normalizePagination({
    required String? nextCursor,
    required bool hasMore,
    String? previousCursor,
  }) {
    if (!hasMore || nextCursor == null || (previousCursor != null && nextCursor == previousCursor)) {
      return (cursor: null, hasMore: false);
    }
    return (cursor: nextCursor, hasMore: true);
  }

  Future<_PageWalkResult> _walkFilteredPages({
    required String initialCursor,
    required Set<String> seenIds,
    required int maxPages,
    bool skipEmpty = false,
    required Future<Result<ProductPage>> Function(String cursor) fetchPage,
    required bool Function() isCurrent,
  }) async {
    final added = <Product>[];
    var cursor = initialCursor;
    String? nextCursor = initialCursor;
    var hasMore = true;
    var attempts = 0;

    while (attempts < maxPages) {
      attempts++;
      final requestedCursor = cursor;
      final Result<ProductPage> result;
      try {
        result = await fetchPage(requestedCursor);
      } catch (_) {
        if (!isCurrent()) {
          return const _PageWalkResult(
            products: [],
            nextCursor: null,
            hasMore: false,
            aborted: true,
            failed: false,
            threw: false,
          );
        }
        return _PageWalkResult(
          products: added,
          nextCursor: requestedCursor,
          hasMore: true,
          aborted: false,
          failed: true,
          threw: true,
        );
      }

      if (!isCurrent()) {
        return const _PageWalkResult(
          products: [],
          nextCursor: null,
          hasMore: false,
          aborted: true,
          failed: false,
          threw: false,
        );
      }

      if (!result.isSuccess || result.value == null) {
        return _PageWalkResult(
          products: added,
          nextCursor: requestedCursor,
          hasMore: true,
          aborted: false,
          failed: true,
          threw: false,
          errorCode: result.errorCode,
        );
      }

      final page = result.value!;
      final filteredByBlocked = _containsBlockedSeller(page.products);
      for (final product in _visibleProducts(page.products)) {
        if (seenIds.add(product.id)) {
          added.add(product);
        }
      }

      final normalized = _normalizePagination(
        nextCursor: page.nextCursor,
        hasMore: page.hasMore,
        previousCursor: requestedCursor,
      );
      nextCursor = normalized.cursor;
      hasMore = normalized.hasMore;

      if (added.isNotEmpty || (!skipEmpty && !filteredByBlocked) || !hasMore || nextCursor == null) {
        break;
      }
      cursor = nextCursor;
    }

    return _PageWalkResult(
      products: added,
      nextCursor: nextCursor,
      hasMore: hasMore,
      aborted: false,
      failed: false,
      threw: false,
    );
  }

  bool _containsBlockedSeller(Iterable<Product> products) =>
      blockedUsers != null && products.any((product) => blockedUsers!.contains(product.userId));

  List<Product> _visibleProducts(Iterable<Product> products) => products
      .where(
        (product) =>
            deletedListings?.contains(product.id) != true &&
            blockedUsers?.contains(product.userId) != true,
      )
      .toList(growable: false);

  void _removeHiddenProducts() {
    if (_disposed) return;
    final homeHadBlocked = _containsBlockedSeller(_homeProducts);
    final searchHadBlocked = _containsBlockedSeller(_searchProducts);
    final homeProducts = _visibleProducts(_homeProducts);
    final searchProducts = _visibleProducts(_searchProducts);
    if (homeProducts.length == _homeProducts.length && searchProducts.length == _searchProducts.length) return;
    final homeEmptied = homeHadBlocked && homeProducts.isEmpty;
    final searchEmptied = searchHadBlocked && searchProducts.isEmpty;
    _homeProducts = homeProducts;
    _searchProducts = searchProducts;
    notifyListeners();

    if (homeEmptied && _hasMore && !_isLoadingMore && _nextCursor != null) {
      unawaited(loadMoreProducts(ignoreBackoff: true));
    }
    if (searchEmptied && hasActiveSearch && _searchHasMore && !_isLoadingMoreSearch && _searchNextCursor != null) {
      unawaited(loadMoreSearchProducts());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _homeRequestSequence++;
    _searchRequestSequence++;
    _searchDebounce?.cancel();
    deletedListings?.removeListener(_removeHiddenProducts);
    blockedUsers?.removeListener(_removeHiddenProducts);
    super.dispose();
  }
}

class _PageWalkResult {
  const _PageWalkResult({
    required this.products,
    required this.nextCursor,
    required this.hasMore,
    required this.aborted,
    required this.failed,
    required this.threw,
    this.errorCode,
  });

  final List<Product> products;
  final String? nextCursor;
  final bool hasMore;
  final bool aborted;
  final bool failed;
  final bool threw;
  final String? errorCode;
}
