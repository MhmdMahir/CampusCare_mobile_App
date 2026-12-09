class ReporterException implements Exception {
  const ReporterException(this.message);
  final String message;
}

class LocationAssignmentException extends ReporterException {
  const LocationAssignmentException()
    : super(
        'This location is no longer assigned to you. Choose an assigned location.',
      );
}

class ReporterNetworkException extends ReporterException {
  const ReporterNetworkException()
    : super('Could not reach Supabase. Check your connection and try again.');
}

class ReporterApiException extends ReporterException {
  const ReporterApiException(super.message, this.status, this.code);

  final int status;
  final String? code;

  bool get retryable => status == 408 || status == 429 || status >= 500;
}

class ReporterSessionExpired extends ReporterException {
  const ReporterSessionExpired()
    : super('Your session expired. Sign in again.');
}

class ReporterAccessRevoked extends ReporterException {
  const ReporterAccessRevoked()
    : super('Ask the campus administrator to enable your reporter account.');
}
