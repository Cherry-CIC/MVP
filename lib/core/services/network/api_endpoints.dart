class ApiEndpoints {
  static const String _apiPrefix = '/api';

  static const String products = '$_apiPrefix/products';
  static const String productsWithDetails = '$_apiPrefix/products/with-details';
  static const String publicProductsWithDetails = '$_apiPrefix/products/public';
  static const String productsRecommended = '$_apiPrefix/products/recommended';
  static const String myProducts = '$_apiPrefix/products/my-products';
  static const String likedProducts = '$products/my-liked-items';
  static String productLike(String productId) =>
      '$products/${Uri.encodeComponent(productId)}/like';

  // Auth sync
  static const String authSync = '$_apiPrefix/auth/sync';

  // Push notifications
  static const String notifications = '$_apiPrefix/notifications';
  static const String notificationDevices = '$notifications/devices';
  static const String notificationUnreadCount = '$notifications/unread-count';
  static const String notificationReadAll = '$notifications/read-all';
  static String notificationRead(String notificationId) => '$notifications/${Uri.encodeComponent(notificationId)}/read';

  // Versioned endpoints (if we need API versioning)
  static const String apiVersion = 'v1';
  static String versioned(String endpoint) => '/$apiVersion$endpoint';

  static const String categories = '$_apiPrefix/categories';
  static const String inpostLockers = '$_apiPrefix/shipping/pickup-points';
  static const String inpostShippingMethods =
      '$_apiPrefix/shipping/shipping-methods';
  static const String charities = '$_apiPrefix/charities';
  static const String likedCharities = '$charities/my-liked-items';
  static String charityById(String charityId) {
    return '$charities/${Uri.encodeComponent(charityId)}';
  }

  static String charityLike(String charityId) =>
      '$charities/${Uri.encodeComponent(charityId)}/like';
  static const String postageSizes = '$_apiPrefix/postage-sizes';
  static const String paymentIntent =
      '$_apiPrefix/payment/create-payment-intent';
  static const String createOrder = '$_apiPrefix/order/create';
  static const String myOrders = '$_apiPrefix/order/my-orders';
  static const String myImpact = '$_apiPrefix/impact/me';
  static const String myImpactVisibility = '$myImpact/visibility';
  static String publicUserImpact(String userId) =>
      '$_apiPrefix/impact/users/${Uri.encodeComponent(userId)}';
  static const String mySales = '$_apiPrefix/order/my-sales';
  static String saleById(String saleId) {
    return '$mySales/${Uri.encodeComponent(saleId)}';
  }

  static String saleShippingLabel(String saleId) {
    return '${saleById(saleId)}/shipping-label';
  }

  static String confirmOrderReceived(String orderId) {
    return '$_apiPrefix/order/${Uri.encodeComponent(orderId)}/confirm-received';
  }

  static String disputeOrder(String orderId) {
    return '$_apiPrefix/order/${Uri.encodeComponent(orderId)}/dispute';
  }

  static String productById(String productId) {
    return '$products/${Uri.encodeComponent(productId)}';
  }

  static String unlistProduct(String productId) => '${productById(productId)}/unlist';
  static String relistProduct(String productId) => '${productById(productId)}/relist';

  static String productWithDetailsById(String productId) {
    return '${productById(productId)}/with-details';
  }

  static String publicProductWithDetailsById(String productId) {
    return '$publicProductsWithDetails/${Uri.encodeComponent(productId)}/with-details';
  }

  static const String reports = '$_apiPrefix/reports';
  static const String blocks = '$_apiPrefix/blocks';
  static String blockUser(String userId) {
    return '$blocks/${Uri.encodeComponent(userId)}';
  }

  static String blockCharity(String charityId) {
    return '$blocks/charities/${Uri.encodeComponent(charityId)}';
  }

  // Auth related
  static const String deleteAccount = '$_apiPrefix/auth/account';
  static const String profile = '$_apiPrefix/auth/profile';

  // Public-only contracts, separate from the authenticated account profile.
  static String publicUserProfile(String userId) =>
      '$_apiPrefix/users/${Uri.encodeComponent(userId)}/profile';
  static String publicUserProducts(String userId) =>
      '$_apiPrefix/users/${Uri.encodeComponent(userId)}/products';
}
