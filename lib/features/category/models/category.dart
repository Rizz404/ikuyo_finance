import 'package:objectbox/objectbox.dart';
import 'package:ikuyo_finance/core/id/entity_id.dart';

enum CategoryType { income, expense }

@Entity()
class Category {
  @Id()
  int id;

  @Unique()
  String ulid;

  // * Self-referencing untuk nested category
  final parent = ToOne<Category>();

  String name;
  int type; // * Stored as int, mapped to CategoryType enum
  String? icon;
  String? color;

  @Property(type: PropertyType.date)
  DateTime createdAt;

  @Property(type: PropertyType.date)
  DateTime updatedAt;

  @Property(type: PropertyType.date)
  DateTime? deletedAt;

  Category({
    this.id = 0,
    String? ulid,
    required this.name,
    required this.type,
    this.icon,
    this.color,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.deletedAt,
  }) : ulid = ulid ?? newEntityId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now();

  // * Helper getters/setters untuk type enum
  CategoryType get categoryType => CategoryType.values[type];
  set categoryType(CategoryType value) => type = value.index;
}
