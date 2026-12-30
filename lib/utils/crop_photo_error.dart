import '../providers/language_provider.dart';
import '../services/api_service.dart';

String cropPhotoError(Object error, LanguageProvider language) {
  final text = error.toString().replaceFirst('Exception: ', '');
  if (text.contains('at most 5 photos')) return language.t('cropPhotosLimit');
  if (text.contains('at most 5 MB')) return language.t('cropPhotosSize');
  if (text.contains('valid JPEG')) return language.t('cropPhotosInvalid');
  if (error is ApiException) {
    return switch (error.statusCode) {
      401 => language.t('cropPhotosSignIn'),
      403 => language.t('cropPhotosForbidden'),
      404 => language.t('cropPhotosMissing'),
      400 => error.message,
      _ => language.t('cropPhotosFailed'),
    };
  }
  return language.t('cropPhotosFailed');
}
