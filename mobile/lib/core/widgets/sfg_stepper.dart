import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';

/// Five-step onboarding stepper (`Account`, `Consent`, `Face scan`, `PIN`, `Review`).
class SfgOnboardingStepper extends StatelessWidget {
  const SfgOnboardingStepper({super.key, required this.currentStep});

  /// 1-indexed active step (`1..5`).
  final int currentStep;

  static const List<String> _labels = [
    'Account',
    'Consent',
    'Face scan',
    'PIN',
    'Review',
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _labels.length; i++) ...[
          Expanded(
            child: _StepNode(
              stepNumber: i + 1,
              label: _labels[i],
              isDone: i + 1 < currentStep,
              isCurrent: i + 1 == currentStep,
            ),
          ),
        ],
      ],
    );
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.stepNumber,
    required this.label,
    required this.isDone,
    required this.isCurrent,
  });

  final int stepNumber;
  final String label;
  final bool isDone;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final bgColor = isDone
        ? AppColors.green
        : isCurrent
        ? AppColors.lintel
        : AppColors.paper;
    final borderColor = isDone
        ? AppColors.green
        : isCurrent
        ? AppColors.lintel
        : AppColors.grey500;
    final textColor = isDone
        ? AppColors.green
        : isCurrent
        ? AppColors.lintel
        : AppColors.slate;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: bgColor,
            border: Border.all(color: borderColor, width: 1.5),
          ),
          alignment: Alignment.center,
          child: isDone
              ? const SfgIcon('check', size: 16, color: AppColors.paper)
              : Text(
                  '$stepNumber',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isCurrent ? AppColors.paper : AppColors.slate,
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: isCurrent || isDone ? FontWeight.w700 : FontWeight.w500,
            color: textColor,
          ),
        ),
      ],
    );
  }
}
