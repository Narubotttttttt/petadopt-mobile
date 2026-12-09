import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_petadopt/services/api_service.dart';
import 'package:mobile_petadopt/theme/app_theme.dart';
import 'package:mobile_petadopt/widgets/app_confirmation_dialog.dart';

class SubmitHealthCheckinScreen extends StatefulWidget {
  final int applicationId;
  final String petName;
  final String petImage;
  final bool isDeceasedReport;

  const SubmitHealthCheckinScreen({
    super.key,
    required this.applicationId,
    required this.petName,
    required this.petImage,
    this.isDeceasedReport = false,
  });

  @override
  State<SubmitHealthCheckinScreen> createState() => _SubmitHealthCheckinScreenState();
}

class _SubmitHealthCheckinScreenState extends State<SubmitHealthCheckinScreen> {
  File? _photo;
  late String _healthStatus;
  final TextEditingController _weightCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  DateTime? _passingDate;
  String _deceasedCause = 'Natural Causes / Old Age';
  String? _notesError;
  bool _isSubmitting = false;
  bool _isCheckingHistory = false;
  Map<String, dynamic>? _currentMonthSubmission;
  Map<String, dynamic>? _latestRoutineSubmission;

  final List<String> _deceasedCauses = [
    'Natural Causes / Old Age',
    'Severe Illness / Medical Condition',
    'Accident / Trauma',
    'Humane Euthanasia (Veterinary Advice)',
    'Sudden Illness / Unknown Cause',
    'Other (specified in notes)',
  ];

  @override
  void initState() {
    super.initState();
    _healthStatus = widget.isDeceasedReport ? 'deceased' : 'healthy';
    _passingDate = DateTime.now();
    if (!widget.isDeceasedReport) {
      _loadSubmissionStatus();
    }
  }

  Future<void> _loadSubmissionStatus() async {
    setState(() => _isCheckingHistory = true);
    try {
      final updates = await ApiService.getMyHealthUpdates(applicationId: widget.applicationId);
      final now = DateTime.now();
      final currentPrefix = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      Map<String, dynamic>? currentMatch;
      Map<String, dynamic>? latestRoutine;

      for (final item in updates) {
        final hStatus = (item['health_status'] ?? '').toString().toLowerCase().trim();
        if (hStatus == 'deceased') continue;
        latestRoutine ??= item;
        final rawDate = (item['check_in_date_raw'] ?? '').toString().trim();
        if (currentMatch == null && rawDate.startsWith(currentPrefix)) {
          currentMatch = item;
        }
      }

      if (mounted) {
        setState(() {
          _currentMonthSubmission = currentMatch;
          _latestRoutineSubmission = latestRoutine;
          _isCheckingHistory = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isCheckingHistory = false);
      }
    }
  }

  String _currentMonthNameYear() {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    final now = DateTime.now();
    return '${months[now.month - 1]} ${now.year}';
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 85);
    if (picked != null && mounted) {
      setState(() => _photo = File(picked.path));
    }
  }

  Future<void> _pickPassingDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _passingDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF475569),
              onPrimary: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _passingDate = picked);
    }
  }

  Future<void> _handleSubmit() async {
    final isDeceased = _healthStatus == 'deceased';

    if (!isDeceased && _photo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please capture or select a recent photo of your pet.',
            style: GoogleFonts.poppins(fontSize: 13),
          ),
          backgroundColor: AppTheme.errorColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    if (isDeceased) {
      final reasonText = _notesCtrl.text.trim();
      if (reasonText.isEmpty) {
        setState(() {
          _notesError = 'Please explain what happened to your pet. This reason is required.';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Please explain what happened to your pet. The explanation field is required.',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            backgroundColor: AppTheme.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        return;
      }

      if (reasonText.length < 10) {
        setState(() {
          _notesError = 'Please provide a more detailed explanation of what happened (at least 10 characters).';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Explanation is too short. Please provide at least 10 characters explaining what happened.',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            backgroundColor: AppTheme.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        return;
      }

      setState(() => _notesError = null);

      final confirmed = await AppConfirmationDialog.show(
        context,
        icon: Icons.favorite_border_rounded,
        iconColor: const Color(0xFF475569),
        iconBackgroundColor: const Color(0xFFF1F5F9),
        title: 'Confirm Life Event Report',
        cancelText: 'Cancel',
        confirmText: 'Confirm',
        confirmColor: const Color(0xFF475569),
      );

      if (confirmed != true) return;
    }

    final weight = isDeceased ? null : double.tryParse(_weightCtrl.text.trim());
    setState(() => _isSubmitting = true);

    String formattedNotes;
    if (isDeceased) {
      final passDateStr = _passingDate != null
          ? '${_passingDate!.year}-${_passingDate!.month.toString().padLeft(2, '0')}-${_passingDate!.day.toString().padLeft(2, '0')}'
          : 'Recent';
      formattedNotes = '[PET LIFE EVENT: DECEASED REPORT]\n'
          'Date of Passing: $passDateStr\n'
          'Cause Category: $_deceasedCause\n'
          'Reason & Circumstances: ${_notesCtrl.text.trim()}';
    } else {
      formattedNotes = _notesCtrl.text.trim();
    }

    try {
      await ApiService.submitHealthUpdate(
        applicationId: widget.applicationId,
        photo: _photo,
        healthStatus: _healthStatus,
        weight: weight,
        notes: formattedNotes,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isDeceased
                  ? 'Deceased report submitted. Awaiting CAWS shelter staff verification.'
                  : 'Monthly health report submitted successfully.',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            backgroundColor: isDeceased ? const Color(0xFF475569) : AppTheme.successColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ApiClient.formatUserErrorMessage(e),
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            backgroundColor: AppTheme.errorColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDeceased = _healthStatus == 'deceased';

    return Scaffold(
      backgroundColor: AppTheme.getBackgroundColor(context),
      appBar: AppBar(
        backgroundColor: AppTheme.getSurfaceColor(context),
        title: Text(
          isDeceased ? 'Report Pet Passing' : 'Monthly Health Check-in',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.getTextPrimary(context),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPetHeader(),
                  if (!isDeceased) ...[
                    const SizedBox(height: 12),
                    _buildSubmissionStatusBanner(),
                  ],
                  const SizedBox(height: 20),
                  if (isDeceased) ...[
                    _buildDeceasedDetailsSection(),
                    const SizedBox(height: 20),
                    _buildPhotoSection(),
                  ] else ...[
                    _buildPhotoSection(),
                    const SizedBox(height: 20),
                    _buildHealthConditionSection(),
                    const SizedBox(height: 20),
                    _buildWeightAndNotesSection(),
                  ],
                ],
              ),
            ),
          ),
          _buildBottomSubmitBar(),
        ],
      ),
    );
  }

  Widget _buildPetHeader() {
    final isDeceased = _healthStatus == 'deceased';
    final isDark = AppTheme.isDark(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.getCardBorder(context)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              widget.petImage,
              width: 52,
              height: 52,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 52,
                height: 52,
                color: isDark ? const Color(0xFF1E293B) : AppTheme.primaryLight,
                child: const Icon(Icons.pets_rounded, color: AppTheme.primary, size: 24),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.petName,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.getTextPrimary(context),
                  ),
                ),
                Text(
                  isDeceased
                      ? 'Official Notification of Pet Passing'
                      : 'Post-Adoption Monthly Health Report',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.getTextSecondary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmissionStatusBanner() {
    if (_isCheckingHistory) {
      return const SizedBox.shrink();
    }
    final isDark = AppTheme.isDark(context);
    final monthLabel = _currentMonthNameYear();

    if (_currentMonthSubmission != null) {
      final dateText = (_currentMonthSubmission!['check_in_date'] ?? monthLabel).toString();
      final rawStatus = (_currentMonthSubmission!['health_status'] ?? '').toString().replaceAll('_', ' ').trim();
      final statusLabel = rawStatus.isNotEmpty
          ? '${rawStatus[0].toUpperCase()}${rawStatus.substring(1)}'
          : 'Submitted';
      final Color greenCol = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? const Color(0xFF059669).withValues(alpha: 0.45) : const Color(0xFFA7F3D0),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_rounded, size: 20, color: greenCol),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Monthly Update Already Submitted ($monthLabel)',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: greenCol,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Submitted on $dateText (Status: $statusLabel). You are all set for this month, or you can submit an extra update below.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: isDark ? const Color(0xFFA7F3D0) : const Color(0xFF065F46),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (_latestRoutineSubmission != null) {
      final lastDate = (_latestRoutineSubmission!['check_in_date'] ?? '').toString();
      if (lastDate.isNotEmpty) {
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.getCardBorder(context)),
          ),
          child: Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: 16,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Last monthly update: $lastDate. No check-in submitted for $monthLabel yet.',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppTheme.getTextSecondary(context),
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }

    return const SizedBox.shrink();
  }

  Widget _buildPhotoSection() {
    final isDeceased = _healthStatus == 'deceased';
    final isTrauma = isDeceased && _deceasedCause == 'Accident / Trauma';
    final isDark = AppTheme.isDark(context);

    String photoTitle;
    String photoSubtitle;
    if (isDeceased) {
      if (isTrauma) {
        photoTitle = '3. Veterinary Document or Memorial Tribute';
        photoSubtitle = 'For traumatic accidents, please upload an official veterinary clinic certificate, burial site photo, or past living memorial photo. Graphic trauma photos are strictly prohibited.';
      } else {
        photoTitle = '3. Pet Photo or Veterinary Document';
        photoSubtitle = 'You may upload a photo of your pet that passed away, a memorial tribute, or an official veterinary document.';
      }
    } else {
      photoTitle = '1. Recent Pet Photo';
      photoSubtitle = 'Take or upload a clear, current photo of your pet.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                photoTitle,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.getTextPrimary(context),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isDeceased
                    ? (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9))
                    : (isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.3) : const Color(0xFFFEE2E2)),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isDeceased
                      ? (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1))
                      : (isDark ? const Color(0xFFEF4444).withValues(alpha: 0.5) : const Color(0xFFF87171)),
                  width: 0.8,
                ),
              ),
              child: Text(
                isDeceased ? 'OPTIONAL' : 'REQUIRED',
                style: GoogleFonts.poppins(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: isDeceased
                      ? (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569))
                      : (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626)),
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          photoSubtitle,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppTheme.getTextSecondary(context),
          ),
        ),
        if (isTrauma) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.25) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? const Color(0xFFEF4444).withValues(alpha: 0.4) : const Color(0xFFFCA5A5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 20, color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Graphic Injury Photos Prohibited',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'To respect animal welfare standards and protect staff from distressing imagery, do not upload graphic or bloody injury photos. Upload a clinic certification, burial proof, or memorial tribute photo.',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF7F1D1D),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),

        if (_photo != null)
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.getCardColor(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isDeceased
                    ? (isDark ? const Color(0xFF64748B) : const Color(0xFF475569))
                    : AppTheme.primary,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      child: Image.file(
                        _photo!,
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.65),
                        shape: const CircleBorder(),
                        child: InkWell(
                          onTap: () {
                            setState(() => _photo = null);
                          },
                          customBorder: const CircleBorder(),
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Photo Selected',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.successColor,
                        ),
                      ),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => _pickPhoto(ImageSource.camera),
                            child: Text(
                              'Retake',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDeceased ? const Color(0xFF475569) : AppTheme.primary,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _pickPhoto(ImageSource.gallery),
                            child: Text(
                              'Gallery',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDeceased ? const Color(0xFF475569) : AppTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickPhoto(ImageSource.camera),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: AppTheme.getCardColor(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.getCardBorder(context)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDeceased
                                ? (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9))
                                : (isDark ? AppTheme.primary.withValues(alpha: 0.2) : AppTheme.primaryLight),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.camera_alt_outlined,
                            color: isDeceased
                                ? (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569))
                                : AppTheme.primary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Take Photo',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.getTextPrimary(context),
                          ),
                        ),
                        Text(
                          'Use Camera',
                          style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.getTextSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => _pickPhoto(ImageSource.gallery),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    decoration: BoxDecoration(
                      color: AppTheme.getCardColor(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppTheme.getCardBorder(context)),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: isDeceased
                                ? (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9))
                                : (isDark ? AppTheme.primary.withValues(alpha: 0.2) : AppTheme.primaryLight),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.photo_library_outlined,
                            color: isDeceased
                                ? (isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569))
                                : AppTheme.primary,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Choose Gallery',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.getTextPrimary(context),
                          ),
                        ),
                        Text(
                          'Select from Device',
                          style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.getTextSecondary(context)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildHealthConditionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '2. General Health Condition',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.getTextPrimary(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Select the option that best describes your pet current status.',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppTheme.getTextSecondary(context),
          ),
        ),
        const SizedBox(height: 10),
        _conditionOption(
          'healthy',
          'Healthy & Active',
          'Eating well, playful, alert, and active.',
          Icons.favorite_border_rounded,
          AppTheme.successColor,
          const Color(0xFFE8F8F1),
        ),
        const SizedBox(height: 8),
        _conditionOption(
          'minor_issue',
          'Minor Issue / Observation',
          'Mild allergy, minor appetite change, or observing symptoms.',
          Icons.healing_outlined,
          AppTheme.warningColor,
          const Color(0xFFFFFBEB),
        ),
        const SizedBox(height: 8),
        _conditionOption(
          'under_treatment',
          'Under Veterinary Treatment',
          'Currently receiving medical care or taking medication.',
          Icons.medical_services_outlined,
          AppTheme.errorColor,
          const Color(0xFFFEEEEE),
        ),
        const SizedBox(height: 8),
        _conditionOption(
          'deceased',
          'Pet Passed Away / Dedication',
          'Notify CAWS of pet passing to update records and create a memorial.',
          Icons.favorite_rounded,
          const Color(0xFF64748B),
          const Color(0xFFF1F5F9),
        ),
      ],
    );
  }

  Widget _conditionOption(
    String key,
    String title,
    String description,
    IconData icon,
    Color accentColor,
    Color bgColor,
  ) {
    final isSelected = _healthStatus == key;
    final isDark = AppTheme.isDark(context);

    return GestureDetector(
      onTap: () {
        setState(() {
          _healthStatus = key;
          _notesError = null;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? accentColor.withValues(alpha: 0.2) : bgColor)
              : AppTheme.getCardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? accentColor : AppTheme.getCardBorder(context),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isSelected
                    ? accentColor.withValues(alpha: isDark ? 0.3 : 0.15)
                    : (isDark ? AppTheme.primary.withValues(alpha: 0.2) : AppTheme.primaryLight),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: isSelected ? accentColor : AppTheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.getTextPrimary(context),
                    ),
                  ),
                  Text(
                    description,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppTheme.getTextSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            // ignore: deprecated_member_use
            Radio<String>(
              value: key,
              // ignore: deprecated_member_use
              groupValue: _healthStatus,
              // ignore: deprecated_member_use
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _healthStatus = val;
                    _notesError = null;
                  });
                }
              },
              activeColor: accentColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeceasedDetailsSection() {
    final passDateStr = _passingDate != null
        ? '${_passingDate!.year}-${_passingDate!.month.toString().padLeft(2, '0')}-${_passingDate!.day.toString().padLeft(2, '0')}'
        : 'Select Date of Passing';
    final isDark = AppTheme.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '2. Pet Passing Details',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.getTextPrimary(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Please share the circumstances to help CAWS update their records respectfully.',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppTheme.getTextSecondary(context),
          ),
        ),
        const SizedBox(height: 10),
        if (!widget.isDeceasedReport)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _healthStatus = 'healthy';
                  _notesError = null;
                });
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 14),
              label: Text(
                'Back to Routine Health Check-in',
                style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.getCardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Date of Passing *',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.getTextPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: _pickPassingDate,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.calendar_today_outlined, size: 18, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                          const SizedBox(width: 10),
                          Text(
                            passDateStr,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _passingDate != null ? AppTheme.getTextPrimary(context) : (isDark ? const Color(0xFF64748B) : Colors.grey),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'Change',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Primary Cause of Passing *',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.getTextPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    value: _deceasedCause,
                    isExpanded: true,
                    icon: Icon(Icons.arrow_drop_down, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                    items: _deceasedCauses.map((cause) {
                      return DropdownMenuItem<String>(
                        value: cause,
                        child: Text(
                          cause,
                          style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _deceasedCause = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Reason Why Pet Died ',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.getTextPrimary(context),
                            ),
                          ),
                          TextSpan(
                            text: '(you can use bisaya) ',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                          TextSpan(
                            text: '*',
                            style: GoogleFonts.poppins(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.3) : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: isDark ? const Color(0xFFEF4444).withValues(alpha: 0.5) : const Color(0xFFF87171), width: 0.8),
                    ),
                    child: Text(
                      'REQUIRED',
                      style: GoogleFonts.poppins(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Please explain in detail what happened to your pet (symptoms, timeline, accident, or veterinary findings) so CAWS can record it respectfully.',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppTheme.getTextSecondary(context),
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 5,
                style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                onChanged: (val) {
                  if (_notesError != null) {
                    setState(() => _notesError = null);
                  }
                },
                decoration: InputDecoration(
                  errorText: _notesError,
                  errorMaxLines: 3,
                  fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  filled: true,
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _notesError != null
                          ? AppTheme.errorColor
                          : (isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                      width: _notesError != null ? 1.5 : 1.0,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: _notesError != null ? AppTheme.errorColor : AppTheme.primary,
                      width: 1.5,
                    ),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.errorColor, width: 1.5),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.errorColor, width: 2.0),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWeightAndNotesSection() {
    final isDark = AppTheme.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '3. Additional Details (Optional)',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.getTextPrimary(context),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.getCardBorder(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current Weight (kg)',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.getTextPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _weightCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  hintText: 'e.g. 12.5',
                  hintStyle: GoogleFonts.poppins(fontSize: 12, color: isDark ? const Color(0xFF64748B) : Colors.grey.shade400),
                  suffixText: 'kg',
                  suffixStyle: GoogleFonts.poppins(fontSize: 12, color: AppTheme.getTextSecondary(context)),
                  fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Observations / Notes',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.getTextPrimary(context),
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                decoration: InputDecoration(
                  hintText: 'Share how your pet is adapting, appetite, favorite activities, or any recent vet check-ups...',
                  hintStyle: GoogleFonts.poppins(fontSize: 12, color: isDark ? const Color(0xFF64748B) : Colors.grey.shade400),
                  fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  filled: true,
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomSubmitBar() {
    final isDeceased = _healthStatus == 'deceased';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      decoration: BoxDecoration(
        color: AppTheme.getSurfaceColor(context),
        border: Border(top: BorderSide(color: AppTheme.getCardBorder(context))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : _handleSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: isDeceased ? const Color(0xFF475569) : AppTheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : Text(
                    isDeceased
                        ? 'Submit Deceased Notification'
                        : 'Submit Monthly Health Report',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
