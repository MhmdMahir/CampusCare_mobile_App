import '../models/category.dart';
import '../models/venue.dart';
import '../services/manage_service.dart';

class ManageListViewModel {
  const ManageListViewModel();

  Future<List<ReportCategory>> categories() => ManageService.categories();
  Future<List<Venue>> venues() => ManageService.venues();
  Future<void> deleteCategory(String id) => ManageService.deleteCategory(id);
  Future<void> deleteVenue(String id) => ManageService.deleteVenue(id);
}
