import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../../models/ball_model.dart';

/// Bottom sheet for editing a previously recorded ball.
class EditBallSheet extends StatefulWidget {
  final BallModel ball;
  final Function(int runs, bool isWicket, String? wicketType, bool isWide,
      bool isNoBall, String? editReason) onEdit;

  const EditBallSheet({required this.ball, required this.onEdit, super.key});

  @override
  State<EditBallSheet> createState() => _EditBallSheetState();
}

class _EditBallSheetState extends State<EditBallSheet> {
  late int _runs;
  late bool _isWicket;
  late bool _isWide;
  late bool _isNoBall;
  final _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _runs = widget.ball.runs;
    _isWicket = widget.ball.isWicket;
    _isWide = widget.ball.isWide;
    _isNoBall = widget.ball.isNoBall;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Edit Ball',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.orange.withOpacity(0.2),
                ),
                child: Text(
                  'Over ${widget.ball.overNumber}.${widget.ball.ballNumber}',
                  style: const TextStyle(
                    color: Colors.orange,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          const Text(
            'RUNS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [0, 1, 2, 3, 4, 6].map((r) {
              final isSelected = _runs == r;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => setState(() => _runs = r),
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: isSelected
                            ? AppColors.adminColor
                            : Colors.white.withOpacity(0.08),
                      ),
                      child: Center(
                        child: Text(
                          '$r',
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white54,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              _buildCheckbox('Wicket', _isWicket,
                  (v) => setState(() => _isWicket = v!)),
              _buildCheckbox(
                  'Wide', _isWide, (v) => setState(() => _isWide = v!)),
              _buildCheckbox('No Ball', _isNoBall,
                  (v) => setState(() => _isNoBall = v!)),
            ],
          ),

          const SizedBox(height: 12),

          TextField(
            controller: _reasonController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Reason for edit (optional)',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () => widget.onEdit(
                _runs,
                _isWicket,
                _isWicket ? 'bowled' : null,
                _isWide,
                _isNoBall,
                _reasonController.text.isEmpty ? null : _reasonController.text,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.adminColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Save Changes',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildCheckbox(
      String label, bool value, ValueChanged<bool?> onChanged) {
    return Expanded(
      child: Row(
        children: [
          Checkbox(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.adminColor,
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
