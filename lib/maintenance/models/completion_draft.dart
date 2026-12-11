class CompletionDraft {
  const CompletionDraft({required this.details, this.photoPaths = const []});

  final String details;
  final List<String> photoPaths;

  bool get isEmpty => details.trim().isEmpty && photoPaths.isEmpty;

  Map<String, dynamic> toJson() => {
        'details': details,
        'photo_paths': photoPaths,
      };

  factory CompletionDraft.fromJson(Map<String, dynamic> json) {
    return CompletionDraft(
      details: json['details'] as String? ?? '',
      photoPaths: (json['photo_paths'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
    );
  }
}
