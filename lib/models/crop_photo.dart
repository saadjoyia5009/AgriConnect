class CropPhoto {
  const CropPhoto({required this.id, required this.url, required this.isCover});

  final int? id;
  final String url;
  final bool isCover;

  factory CropPhoto.fromJson(Map<String, dynamic> json) => CropPhoto(
    id: json['id'] is int ? json['id'] as int : null,
    url: json['url']?.toString() ?? '',
    isCover: json['is_cover'] == true,
  );

  Map<String, dynamic> toJson() => {'id': id, 'url': url, 'is_cover': isCover};
}
