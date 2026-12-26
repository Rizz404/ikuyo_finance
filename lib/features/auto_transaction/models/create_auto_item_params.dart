import 'package:ikuyo_finance/features/auto_transaction/models/auto_item_template.dart';

class CreateAutoItemParams {
  final String groupUlid;
  final AutoItemTemplate template;
  final int sortOrder;

  const CreateAutoItemParams({
    required this.groupUlid,
    required this.template,
    required this.sortOrder,
  });
}
