import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_petadopt/services/api_service.dart';
import 'package:mobile_petadopt/theme/app_theme.dart';

class PetMedicalCardScreen extends StatefulWidget {
  final int petId;
  final int? applicationId;
  final String? petName;
  final String? petImage;

  const PetMedicalCardScreen({
    super.key,
    required this.petId,
    this.applicationId,
    this.petName,
    this.petImage,
  });

  @override
  State<PetMedicalCardScreen> createState() => _PetMedicalCardScreenState();
}

class _PetMedicalCardScreenState extends State<PetMedicalCardScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _passport;

  @override
  void initState() {
    super.initState();
    _fetchPassport();
  }

  Future<void> _fetchPassport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await ApiService.getPetMedicalPassport(widget.petId);
      if (mounted) {
        setState(() {
          _passport = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = ApiClient.formatUserErrorMessage(e);
          _isLoading = false;
        });
      }
    }
  }

  void _showRecordVetVaccineSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RecordVetVaccineModal(
        petId: widget.petId,
        onSuccess: () {
          _fetchPassport();
        },
      ),
    );
  }

  void _showProofImageDialog(String photoUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  photoUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.6),
                radius: 18,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 18),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pet = _passport?['pet'] as Map<String, dynamic>?;
    final guardian = _passport?['guardian'] as Map<String, dynamic>?;
    final summary = _passport?['clinical_summary'] as Map<String, dynamic>?;
    final records = (_passport?['records'] as List<dynamic>? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final petDisplayName = pet?['name'] as String? ?? widget.petName ?? 'Pet Health Card';

    return Scaffold(
      backgroundColor: AppTheme.getBackgroundColor(context),
      appBar: AppBar(
        title: Text(
          petDisplayName.isNotEmpty ? '$petDisplayName Health Card' : 'Pet Health Card',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.getTextPrimary(context),
          ),
        ),
        backgroundColor: AppTheme.getSurfaceColor(context),
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppTheme.getTextPrimary(context)),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton(
            onPressed: _fetchPassport,
            child: Text(
              'Refresh',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: (!_isLoading && _errorMessage == null)
          ? Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: AppTheme.getSurfaceColor(context),
                border: Border(top: BorderSide(color: AppTheme.getCardBorder(context))),
              ),
              child: SafeArea(
                child: ElevatedButton.icon(
                  onPressed: _showRecordVetVaccineSheet,
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: Text(
                    'Record Vet Vaccination / Booster',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.primary),
            )
          : _errorMessage != null
              ? _buildErrorView()
              : RefreshIndicator(
                  onRefresh: _fetchPassport,
                  color: AppTheme.primary,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPetCard(pet, guardian),
                        const SizedBox(height: 12),
                        _buildStatusSummary(summary),
                        _buildKaponScheduleCard(summary),
                        const SizedBox(height: 16),
                        _buildMedicalHistory(records),
                        const SizedBox(height: 20),
                        _buildAdvisoryFooter(),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Could Not Load Health Card',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage ?? 'Unable to retrieve clinical records.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _fetchPassport,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: Text(
                'Try Again',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPetCard(
    Map<String, dynamic>? pet,
    Map<String, dynamic>? guardian,
  ) {
    final registryNo = pet?['registry_number'] as String? ?? 'CAWS-PET-${widget.petId.toString().padLeft(5, '0')}';
    final petName = pet?['name'] as String? ?? widget.petName ?? 'Pet';
    final petType = pet?['type'] as String? ?? 'Pet';
    final breed = pet?['breed'] as String? ?? 'Mixed Breed';
    final age = pet?['age'] as String? ?? '';
    final gender = pet?['gender'] as String? ?? '';
    final photoUrl = pet?['photo_url'] as String? ?? widget.petImage ?? '';

    final guardianName = guardian?['name'] as String? ?? 'Adopter';
    final adopterCode = guardian?['adopter_code'] as String? ?? '';
    final guardianPhone = guardian?['phone'] as String? ?? '';
    final isDark = AppTheme.isDark(context);

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.getCardBorder(context)),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Registry Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF146970),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'CAWS HEALTH CARD',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: Colors.white,
                  ),
                ),
                Text(
                  registryNo,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: const Color(0xFFB0E9ED),
                  ),
                ),
              ],
            ),
          ),

          // Pet Information
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: photoUrl.isNotEmpty
                      ? Image.network(
                          photoUrl,
                          width: 58,
                          height: 58,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 58,
                            height: 58,
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF0FBFB),
                            alignment: Alignment.center,
                            child: Text(
                              'PET',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        )
                      : Container(
                          width: 58,
                          height: 58,
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF0FBFB),
                          alignment: Alignment.center,
                          child: Text(
                            'PET',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        petName,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                      Text(
                        '$breed • $petType',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppTheme.getTextSecondary(context),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (gender.isNotEmpty) _buildChip(gender),
                          if (gender.isNotEmpty && age.isNotEmpty) const SizedBox(width: 6),
                          if (age.isNotEmpty) _buildChip(age),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),

          // Guardian Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Guardian: $guardianName${adopterCode.isNotEmpty ? ' ($adopterCode)' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    ),
                  ),
                ),
                if (guardianPhone.isNotEmpty && guardianPhone != 'N/A')
                  Text(
                    guardianPhone,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label) {
    final isDark = AppTheme.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
        ),
      ),
    );
  }

  Widget _buildStatusSummary(Map<String, dynamic>? summary) {
    final status = summary?['vaccine_status'] as String? ?? 'Not Vaccinated';
    final latestVac = summary?['latest_vaccine_date'] as String?;
    final latestDeworming = summary?['latest_deworming_date'] as String?;
    final totalRecords = summary?['total_records_count'] as int? ?? 0;
    final isDark = AppTheme.isDark(context);

    Color statusColor;
    String statusLabel;

    if (status == 'Up to Date' || latestVac != null) {
      statusColor = isDark ? const Color(0xFF2DD4BF) : const Color(0xFF15838B);
      statusLabel = 'PROTECTED';
    } else {
      statusColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
      statusLabel = 'RECORDED';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getCardBorder(context)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'CLINICAL STATUS',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.2 : 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildMetricCol(
                  'Last Vaccine',
                  latestVac ?? 'None',
                  AppTheme.getTextPrimary(context),
                ),
              ),
              Container(width: 1, height: 28, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _buildMetricCol(
                    'Deworming',
                    latestDeworming ?? 'Pending',
                    AppTheme.getTextPrimary(context),
                  ),
                ),
              ),
              Container(width: 1, height: 28, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _buildMetricCol(
                    'Total Logs',
                    '$totalRecords',
                    AppTheme.getTextPrimary(context),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKaponScheduleCard(Map<String, dynamic>? summary) {
    if (summary == null) {
      return const SizedBox.shrink();
    }
    final bool isNeutered = summary['is_neutered'] == true;
    final String kStatus = (summary['kapon_status'] ?? '').toString().toLowerCase().trim();

    if (isNeutered || kStatus == 'completed' || kStatus.isEmpty || kStatus == 'not_applicable') {
      return const SizedBox.shrink();
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    if (kStatus == 'scheduled') {
      final String kDate = (summary['kapon_scheduled_date'] ?? 'To be confirmed').toString();
      final String kVenue = (summary['kapon_venue'] ?? '').toString().trim();
      final String kInstructions = (summary['kapon_instructions'] ?? '').toString().trim();
      final Color accent = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
      final Color borderCol = isDark
          ? const Color(0xFF0284C7).withValues(alpha: 0.35)
          : const Color(0xFFBAE6FD);
      final Color bgTint = isDark
          ? const Color(0xFF082F49).withValues(alpha: 0.3)
          : const Color(0xFFF0F9FF);

      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.event_available_rounded, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        'KAPON SCHEDULE & VENUE',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: bgTint,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'SCHEDULED',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.schedule_rounded, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: AppTheme.getTextPrimary(context),
                        ),
                        children: [
                          TextSpan(
                            text: 'Date & Time: ',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                          TextSpan(
                            text: kDate,
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.location_on_rounded, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: AppTheme.getTextPrimary(context),
                        ),
                        children: [
                          TextSpan(
                            text: 'Where to Go: ',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w600,
                              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                            ),
                          ),
                          TextSpan(
                            text: kVenue.isNotEmpty ? kVenue : 'To be confirmed by shelter',
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (kInstructions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: bgTint,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pre-Surgery Instructions',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        kInstructions,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.getTextPrimary(context),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    if (kStatus == 'awaiting_schedule') {
      final Color amberCol = isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      final Color amberBorder = isDark
          ? const Color(0xFFD97706).withValues(alpha: 0.35)
          : const Color(0xFFFDE68A);
      final Color amberBg = isDark
          ? const Color(0xFF451A03).withValues(alpha: 0.3)
          : const Color(0xFFFFFBEB);

      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: amberBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: amberBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.medical_services_outlined, size: 16, color: amberCol),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Awaiting Shelter Kapon Schedule',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: amberCol,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Your pet is in the post-adoption Kapon queue. Venue, date, and pre-op instructions will appear here once assigned.',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildMetricCol(String title, String value, Color valColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 9.5,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF94A3B8),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: valColor,
          ),
        ),
      ],
    );
  }

  Widget _buildMedicalHistory(List<Map<String, dynamic>> rawRecords) {
    final isDark = AppTheme.isDark(context);
    final records = rawRecords
        .where((r) => (r['verification_status'] ?? '').toString().toLowerCase().trim() != 'rejected')
        .toList()
      ..sort((a, b) {
        final dateA = (a['date'] ?? '').toString();
        final dateB = (b['date'] ?? '').toString();
        final cmpDate = dateB.compareTo(dateA);
        if (cmpDate != 0) return cmpDate;
        final idA = (a['id'] as num?)?.toInt() ?? 0;
        final idB = (b['id'] as num?)?.toInt() ?? 0;
        return idB.compareTo(idA);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Medical History',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            Row(
              children: [
                Text(
                  '${records.length} record${records.length == 1 ? '' : 's'}',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: _showRecordVetVaccineSheet,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: isDark ? const Color(0xFF3B82F6).withValues(alpha: 0.5) : const Color(0xFFBFDBFE)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 13, color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB)),
                        const SizedBox(width: 3),
                        Text(
                          'Add Record',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (records.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: AppTheme.getCardColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.getCardBorder(context)),
            ),
            child: Column(
              children: [
                Icon(Icons.health_and_safety_outlined, size: 36, color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8)),
                const SizedBox(height: 8),
                Text(
                  'No medical records logged yet.',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.getTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Did you bring your pet to a private clinic? Tap "Record Vet Vaccination / Booster" below to register it.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppTheme.getTextSecondary(context),
                  ),
                ),
              ],
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: records.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              return _buildRecordRow(records[index]);
            },
          ),
      ],
    );
  }

  Widget _buildRecordRow(Map<String, dynamic> log) {
    final category = (log['category'] as String? ?? '').toLowerCase();
    final categoryLabel = log['category_label'] as String? ?? 'Treatment';
    final vaccineName = log['vaccine_name'] as String?;
    final dateFormatted = log['date_formatted'] as String? ?? 'N/A';
    final administeredBy = log['administered_by'] as String? ?? 'Shelter Staff';
    final isExternal = log['is_external'] == true;
    final clinicName = log['clinic_name'] as String?;
    final proofPhotoUrl = log['proof_photo_url'] as String?;
    final verificationStatus = (log['verification_status'] ?? 'verified').toString().toLowerCase().trim();
    final verifierName = (log['verifier_name'] ?? '').toString().trim();
    final verifierRole = (log['verifier_role'] ?? '').toString().trim();
    final isDark = AppTheme.isDark(context);

    final isVaccination = category == 'vaccination';
    final isDeworming = category == 'deworming';

    final Color badgeBg = isVaccination
        ? (isDark ? const Color(0xFF0E7490).withValues(alpha: 0.3) : const Color(0xFFE6F4F5))
        : (isDeworming
            ? (isDark ? const Color(0xFF581C87).withValues(alpha: 0.3) : const Color(0xFFF3E8FF))
            : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)));
    final Color badgeColor = isVaccination
        ? (isDark ? const Color(0xFF22D3EE) : const Color(0xFF15838B))
        : (isDeworming
            ? (isDark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE))
            : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)));

    final primaryTitle = (vaccineName != null &&
            vaccineName.trim().isNotEmpty &&
            vaccineName.trim().toLowerCase() != category)
        ? vaccineName.trim()
        : categoryLabel;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getCardBorder(context)),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.02),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _showRecordDetails(log, primaryTitle, categoryLabel),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              categoryLabel.toUpperCase(),
                              style: GoogleFonts.poppins(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          if (isExternal) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF4C1D95).withValues(alpha: 0.4) : const Color(0xFFF5F3FF),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: isDark ? const Color(0xFF7C3AED).withValues(alpha: 0.5) : const Color(0xFFDDD6FE)),
                              ),
                              child: Text(
                                'EXTERNAL VET',
                                style: GoogleFonts.poppins(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                  color: isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: verificationStatus == 'pending'
                                    ? (isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFFFBEB))
                                    : (isDark ? const Color(0xFF064E3B).withValues(alpha: 0.35) : const Color(0xFFECFDF5)),
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: verificationStatus == 'pending'
                                      ? (isDark ? const Color(0xFFD97706).withValues(alpha: 0.5) : const Color(0xFFFDE68A))
                                      : (isDark ? const Color(0xFF059669).withValues(alpha: 0.5) : const Color(0xFFA7F3D0)),
                                ),
                              ),
                              child: Text(
                                verificationStatus == 'pending' ? 'IN REVIEW' : 'VERIFIED',
                                style: GoogleFonts.poppins(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                  color: verificationStatus == 'pending'
                                      ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309))
                                      : (isDark ? const Color(0xFF34D399) : const Color(0xFF059669)),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: Text(
                        dateFormatted,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  primaryTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.getTextPrimary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isExternal ? Icons.local_hospital_outlined : Icons.verified_user_outlined,
                              size: 13,
                              color: isExternal ? const Color(0xFF7C3AED) : const Color(0xFF15838B),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                isExternal && clinicName != null && clinicName.isNotEmpty
                                    ? clinicName
                                    : 'Administered by: $administeredBy',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                  color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (proofPhotoUrl != null && proofPhotoUrl.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => _showProofImageDialog(proofPhotoUrl),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: isDark ? const Color(0xFF3B82F6).withValues(alpha: 0.5) : const Color(0xFFBFDBFE)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.receipt_long_outlined, size: 13, color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB)),
                              const SizedBox(width: 4),
                              Text(
                                'Proof',
                                style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (isExternal && verificationStatus == 'verified' && verifierName.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        size: 13,
                        color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          'Verified by $verifierName${verifierRole.isNotEmpty ? ' ($verifierRole)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showRecordDetails(Map<String, dynamic> log, String title, String categoryLabel) {
    final dateFormatted = log['date_formatted'] as String? ?? 'N/A';
    final administeredBy = log['administered_by'] as String? ?? 'Shelter Staff';
    final isExternal = log['is_external'] == true;
    final clinicName = log['clinic_name'] as String?;
    final proofPhotoUrl = log['proof_photo_url'] as String?;
    final nextDue = log['next_due_formatted'] as String?;
    final verificationStatus = (log['verification_status'] ?? 'verified').toString().toLowerCase().trim();
    final verifierName = (log['verifier_name'] ?? '').toString().trim();
    final verifierRole = (log['verifier_role'] ?? '').toString().trim();
    final verifiedAt = (log['verified_at_formatted'] ?? '').toString().trim();
    final isDark = AppTheme.isDark(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Clinical Administration Record',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: Icon(Icons.close, size: 18, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                      onPressed: () => Navigator.pop(ctx),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildDetailTile('Treatment / Dose', title),
                _buildDetailTile('Record Category', categoryLabel),
                _buildDetailTile('Administration Date', dateFormatted),
                if (nextDue != null && nextDue.isNotEmpty)
                  _buildDetailTile('Next Booster Due', nextDue),
                _buildDetailTile(
                  'Administered By',
                  isExternal && clinicName != null && clinicName.isNotEmpty
                      ? '$clinicName ($administeredBy)'
                      : administeredBy,
                ),
                _buildDetailTile(
                  'Facility Source',
                  isExternal
                      ? 'Private Veterinary Clinic'
                      : 'CDO Animal Welfare Society (CAWS)',
                ),
                _buildDetailTile(
                  'Verification Status',
                  isExternal
                      ? (verificationStatus == 'pending'
                          ? 'Pending Shelter Verification'
                          : 'Verified External Submission')
                      : 'Official Shelter Record Verified',
                ),
                if (verifierName.isNotEmpty)
                  _buildDetailTile(
                    'Verified By',
                    '$verifierName${verifierRole.isNotEmpty ? ' ($verifierRole)' : ''}${verifiedAt.isNotEmpty ? ' ($verifiedAt)' : ''}',
                  ),
                if (proofPhotoUrl != null && proofPhotoUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Veterinary Card / Receipt Proof',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      _showProofImageDialog(proofPhotoUrl);
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 140,
                        width: double.infinity,
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              proofPhotoUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  'Unable to load photo',
                                  style: GoogleFonts.poppins(fontSize: 11, color: AppTheme.getTextSecondary(context)),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.fullscreen, color: Colors.white, size: 14),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Tap to expand',
                                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailTile(String label, String value) {
    final isDark = AppTheme.isDark(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdvisoryFooter() {
    final isDark = AppTheme.isDark(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.verified_outlined,
            size: 18,
            color: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF15838B),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Official record of clinical care administered at CAWS and registered veterinary clinics. Present this card to your veterinarian during routine checkups.',
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordVetVaccineModal extends StatefulWidget {
  final int petId;
  final VoidCallback onSuccess;

  const _RecordVetVaccineModal({
    required this.petId,
    required this.onSuccess,
  });

  @override
  State<_RecordVetVaccineModal> createState() => _RecordVetVaccineModalState();
}

class _RecordVetVaccineModalState extends State<_RecordVetVaccineModal> {
  static final List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String _formatDate(DateTime dt) {
    return '${_months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _formatDateIso(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  String _category = 'vaccination';
  final TextEditingController _vaccineNameCtrl = TextEditingController(text: '5-in-1 (DHPP)');
  final TextEditingController _clinicCtrl = TextEditingController();
  final TextEditingController _vetCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  DateTime _adminDate = DateTime.now();

  File? _proofPhoto;
  bool _isSubmitting = false;
  String? _errorMessage;

  final Map<String, List<String>> _suggestions = {
    'vaccination': ['5-in-1 (DHPP)', 'Rabies Vaccine', '6-in-1 Combo', 'Bordetella (Kennel Cough)', 'FVRCP (Cats)'],
    'deworming': ['Heartgard Plus', 'Pyrantel Pamoate', 'Drontal Plus', 'NexGard Spectra'],
    'checkup': ['Annual Physical Wellness', 'Dental Exam & Scaling', 'Post-Adoption General Checkup'],
    'treatment': ['Flea & Tick Prevention', 'Ear Care Treatment', 'Skin & Allergy Care'],
  };

  @override
  void dispose() {
    _vaccineNameCtrl.dispose();
    _clinicCtrl.dispose();
    _vetCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _onCategoryChanged(String newCat) {
    setState(() {
      _category = newCat;
      if (newCat == 'vaccination') {
        _vaccineNameCtrl.text = '5-in-1 (DHPP)';
      } else if (newCat == 'deworming') {
        _vaccineNameCtrl.text = 'Heartgard Plus';
      } else {
        _vaccineNameCtrl.text = '';
      }
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, imageQuality: 85);
      if (picked != null && mounted) {
        setState(() {
          _proofPhoto = File(picked.path);
          _errorMessage = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'Unable to select image.');
      }
    }
  }

  Future<void> _pickAdminDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _adminDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primary,
              onPrimary: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _adminDate = picked;
      });
    }
  }

  Future<void> _handleSubmit() async {
    final clinic = _clinicCtrl.text.trim();
    final vaccine = _vaccineNameCtrl.text.trim();

    if (clinic.isEmpty) {
      setState(() => _errorMessage = 'Please enter the veterinary clinic name.');
      return;
    }
    if (vaccine.isEmpty) {
      setState(() => _errorMessage = 'Please specify the vaccine or medication name.');
      return;
    }
    if (_proofPhoto == null) {
      setState(() => _errorMessage = 'Please upload a photo of the veterinary card, booklet, or official receipt.');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await ApiService.submitExternalMedicalLog(
        petId: widget.petId,
        category: _category,
        vaccineName: vaccine,
        date: _formatDateIso(_adminDate),
        nextDueDate: null,
        clinicName: clinic,
        veterinarian: _vetCtrl.text.trim().isNotEmpty ? _vetCtrl.text.trim() : null,
        proofPhoto: _proofPhoto!,
        notes: _notesCtrl.text.trim().isNotEmpty ? _notesCtrl.text.trim() : null,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Veterinary vaccination record submitted. Health card updated.'),
            backgroundColor: Color(0xFF15838B),
            behavior: SnackBarBehavior.floating,
          ),
        );
        widget.onSuccess();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMessage = ApiClient.formatUserErrorMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentSuggestions = _suggestions[_category] ?? [];
    final isDark = AppTheme.isDark(context);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Record Vet Vaccination',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Log visits to private clinics to update CAWS records',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.getTextSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(Icons.close, size: 20, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                  onPressed: () => Navigator.pop(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, size: 16, color: Color(0xFFDC2626)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Category Selector
            Text(
              'Record Category *',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _buildCategoryTab('vaccination', 'Vaccination'),
                const SizedBox(width: 8),
                _buildCategoryTab('deworming', 'Deworming'),
                const SizedBox(width: 8),
                _buildCategoryTab('checkup', 'Checkup'),
              ],
            ),
            const SizedBox(height: 14),

            // Vaccine / Dose Name
            Text(
              _category == 'vaccination'
                  ? 'Vaccine Administered *'
                  : (_category == 'deworming' ? 'Deworming Medication *' : 'Treatment / Reason *'),
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _vaccineNameCtrl,
              style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
              decoration: InputDecoration(
                filled: true,
                fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                ),
              ),
            ),
            if (currentSuggestions.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: currentSuggestions.map((sug) {
                  return InkWell(
                    onTap: () {
                      setState(() => _vaccineNameCtrl.text = sug);
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        sug,
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 14),

            // Date Administered
            Text(
              'Date Administered *',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: _pickAdminDate,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _formatDate(_adminDate),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.getTextPrimary(context),
                      ),
                    ),
                    const Icon(Icons.calendar_today_outlined, size: 14, color: AppTheme.primary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'CAWS shelter staff will verify your submitted proof and schedule the next booster due date.',
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 14),

            // Clinic Name & Attending Vet
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Veterinary Clinic *',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _clinicCtrl,
                        style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Veterinarian (Optional)',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.getTextPrimary(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _vetCtrl,
                        style: GoogleFonts.poppins(fontSize: 13, color: AppTheme.getTextPrimary(context)),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Proof Photo Upload (Required)
            Text(
              'Proof Photo (Vet Card Sticker or Receipt) *',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            if (_proofPhoto != null)
              Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      _proofPhoto!,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: InkWell(
                        onTap: () => setState(() => _proofPhoto = null),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF15838B),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Photo Attached',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1), style: BorderStyle.solid),
                ),
                child: Column(
                  children: [
                    Icon(Icons.photo_camera_back_outlined, size: 28, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
                    const SizedBox(height: 6),
                    Text(
                      'Attach a clear photo of the veterinary booklet or sticker page',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppTheme.getTextSecondary(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt_outlined, size: 14),
                          label: Text(
                            'Camera',
                            style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                            foregroundColor: AppTheme.primary,
                            elevation: 0,
                            side: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () => _pickPhoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined, size: 14),
                          label: Text(
                            'Gallery',
                            style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                            foregroundColor: AppTheme.primary,
                            elevation: 0,
                            side: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _handleSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(
                        'Save Vaccination Record',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTab(String cat, String label) {
    final isSelected = _category == cat;
    final isDark = AppTheme.isDark(context);
    return Expanded(
      child: InkWell(
        onTap: () => _onCategoryChanged(cat),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? AppTheme.primary
                : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? AppTheme.primary
                  : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? Colors.white
                  : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }
}
