import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';

class UpdateAutoItemParams {
  final String ulid;
  final int? sortOrder;
  final bool? isActive;
  final AutoItemTemplate? template;

  const UpdateAutoItemParams({
    required this.ulid,
    this.sortOrder,
    this.isActive,
    this.template,
  });
}
