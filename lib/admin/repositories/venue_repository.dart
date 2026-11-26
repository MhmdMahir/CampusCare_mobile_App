import '../../shared/models/venue.dart';
import '../../shared/services/database_service.dart';

abstract interface class VenueRepository {
  Future<List<Venue>> getAll();
  Future<void> insert(Venue venue);
  Future<void> update(Venue venue);
  Future<void> delete(int id);
}

class SqfliteVenueRepository implements VenueRepository {
  const SqfliteVenueRepository();

  DatabaseService get _db => DatabaseService.instance;

  @override
  Future<List<Venue>> getAll() => _db.venues();

  @override
  Future<void> insert(Venue venue) => _db.insertVenue(venue);

  @override
  Future<void> update(Venue venue) => _db.updateVenue(venue);

  @override
  Future<void> delete(int id) => _db.deleteVenue(id);
}
