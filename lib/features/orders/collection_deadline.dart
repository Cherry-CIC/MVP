/// The agreed 72-hour collection window, anchored to recorded locker arrival.
/// Never pass the time the app opened as [arrivedAt]. The backend persists
/// `shipment.collectionDeadlineAt`; this helper is used by tests and previews.
DateTime collectionDeadlineFromArrival(DateTime arrivedAt) => arrivedAt.toUtc().add(const Duration(hours: 72));
