import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';

class SheetListRow extends StatelessWidget {
  final int? index;
  final String title;
  final bool showDelete;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onDelete;

  const SheetListRow({
    super.key,
    this.index,
    required this.title,
    required this.showDelete,
    required this.onTap,
    required this.onLongPress,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            if (index != null) ...[
              SizedBox(
                width: 22,
                child: Text(
                  '$index',
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const HGapMd(),
            ],
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.bodyLarge.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimaryColor(context),
                ),
              ),
            ),
            const HGapSm(),
            if (showDelete)
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppTheme.errorColor,
                ),
              )
            else
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTheme.textSecondaryColor(context),
              ),
          ],
        ),
      ),
    );
  }
}
