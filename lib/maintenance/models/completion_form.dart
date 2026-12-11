class CompletionForm {
  static const maxPhotos = 3;
  static const minDetailsLength = 10;
  static const maxDetailsLength = 1000;
  static const maxPhotoBytes = 10 * 1024 * 1024;

  static String? validatePhotos(int count) {
    if (count < 1) return 'Add at least 1 photo of the finished work.';
    if (count > maxPhotos) return 'You can add up to $maxPhotos photos.';
    return null;
  }

  static String? validateDetails(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'Describe the work you did.';
    if (trimmed.length < minDetailsLength) {
      return 'Add a bit more detail (at least $minDetailsLength characters).';
    }
    if (trimmed.length > maxDetailsLength) {
      return 'Keep it under $maxDetailsLength characters.';
    }
    return null;
  }

  static String? validatePhotoSize(int bytes) {
    if (bytes <= 0) return 'This photo is empty. Please choose another one.';
    if (bytes > maxPhotoBytes) {
      return 'This photo is too large. The limit is 10 MB.';
    }
    return null;
  }
}
