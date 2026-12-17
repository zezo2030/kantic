import 'package:equatable/equatable.dart';

class BranchEntity extends Equatable {
  final String id;
  final String nameAr;
  final String nameEn;
  final String location;
  final String status; // 'active', 'inactive', 'maintenance'
  final String? descriptionAr;
  final String? descriptionEn;
  final String? contactPhone;
  final String? whatsappPhone;
  final Map<String, dynamic>? workingHours;
  final List<String>? amenities;
  final String? videoUrl;
  final String? videoCoverUrl;
  final String? coverImage;
  final List<String>? images;
  final double? latitude;
  final double? longitude;
  final double? rating;
  final int? reviewsCount;
  final List<dynamic>? offers;
  // Hall-related fields (merged from Hall entity)
  final Map<String, dynamic>? priceConfig;
  final bool? isDecorated;
  final List<String>? hallFeatures;
  final List<String>? hallImages;
  final String? hallVideoUrl;
  final String? hallStatus; // 'available', 'maintenance', 'reserved'
  final bool hasEventBookings;
  final bool hasSchoolTrips;
  final DateTime createdAt;
  final DateTime updatedAt;

  const BranchEntity({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.location,
    required this.status,
    this.descriptionAr,
    this.descriptionEn,
    this.contactPhone,
    this.whatsappPhone,
    this.workingHours,
    this.amenities,
    this.videoUrl,
    this.videoCoverUrl,
    this.coverImage,
    this.images,
    this.latitude,
    this.longitude,
    this.rating,
    this.reviewsCount,
    this.offers,
    this.priceConfig,
    this.isDecorated,
    this.hallFeatures,
    this.hallImages,
    this.hallVideoUrl,
    this.hallStatus,
    this.hasEventBookings = true,
    this.hasSchoolTrips = true,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  List<Object?> get props => [
    id,
    nameAr,
    nameEn,
    location,
    status,
    descriptionAr,
    descriptionEn,
    contactPhone,
    whatsappPhone,
    workingHours,
    amenities,
    videoUrl,
    videoCoverUrl,
    coverImage,
    images,
    latitude,
    longitude,
    rating,
    reviewsCount,
    offers,
    priceConfig,
    isDecorated,
    hallFeatures,
    hallImages,
    hallVideoUrl,
    hallStatus,
    hasEventBookings,
    hasSchoolTrips,
    createdAt,
    updatedAt,
  ];
}
