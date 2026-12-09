import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_petadopt/screens/adoption/adopted_pet_hub_screen.dart';
import 'package:mobile_petadopt/services/api_service.dart';
import 'package:mobile_petadopt/theme/app_theme.dart';
import 'package:mobile_petadopt/widgets/download_contract_button.dart';
import 'package:mobile_petadopt/widgets/skeleton_loader.dart';
import 'package:mobile_petadopt/widgets/sign_contract_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MyApplicationsScreen extends StatefulWidget {
  final String? initialFilter;
  final List<Map<String, dynamic>>? initialApplications;

  const MyApplicationsScreen({
    super.key,
    this.initialFilter,
    this.initialApplications,
  });

  @override
  State<MyApplicationsScreen> createState() => _MyApplicationsScreenState();
}

class _MyApplicationsScreenState extends State<MyApplicationsScreen> {
  List<Map<String, dynamic>> _applications = [];
  bool _isLoading = true;
  late String _selectedFilter;

  @override
  void initState() {
    super.initState();
    String filter = widget.initialFilter ?? 'all';
    if (filter == 'declined') filter = 'archived';
    _selectedFilter = filter;
    _loadCachedApplications();
    _fetchApplications();
  }

  bool _isArchived(Map<String, dynamic> app) {
    if (app['is_archived'] == true || app['isArchived'] == true) return true;
    final status = (app['status'] as String? ?? '').toLowerCase();
    final isAdoptedByOther = app['isAdoptedByOther'] == true;
    final isArchivedDueToAdoption = app['is_archived_due_to_adoption'] == true;
    return status == 'rejected' || status == 'returned' || isAdoptedByOther || isArchivedDueToAdoption;
  }

  int _getSortPriority(Map<String, dynamic> app) {
    if (_isArchived(app)) return 100; // Archived applications transfer to bottom / archive tab

    final status = (app['status'] as String? ?? '').toLowerCase();
    final isFinalized = app['is_finalized'] == true || app['isFinalized'] == true;
    final isSigned = app['is_signed'] == true || app['is_pre_signed'] == true;
    final sigRequired = app['signature_required'] == true;

    if (status == 'approved') {
      // Old or new accepted request:
      // If signature is required or not yet pre-signed -> Tier 0 (FIRST to show so adopter can pre-sign immediately!)
      if (sigRequired || !isSigned) return 0;
      // Pre-signed, awaiting physical verification / scheduled pickup -> Tier 1
      if (!isFinalized) return 1;
      // Finalized adoption -> Tier 2
      return 2;
    }

    if (status == 'pending' || status == 'under_review') {
      return 3; // Pending applications under review
    }

    if (status == 'adopted') {
      return 4;
    }

    return 5;
  }

  List<Map<String, dynamic>> _sortApplications(List<Map<String, dynamic>> list) {
    final sorted = List<Map<String, dynamic>>.from(list);
    sorted.sort((a, b) {
      final pA = _getSortPriority(a);
      final pB = _getSortPriority(b);
      if (pA != pB) return pA.compareTo(pB);

      // Within same priority, sort newest activity/update or creation date first
      final dateA = DateTime.tryParse(a['updated_at'] ?? a['created_at'] ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final dateB = DateTime.tryParse(b['updated_at'] ?? b['created_at'] ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return dateB.compareTo(dateA);
    });
    return sorted;
  }

  Future<void> _loadCachedApplications() async {
    // 1. Immediately apply initial in-memory applications if supplied
    if (widget.initialApplications != null && widget.initialApplications!.isNotEmpty) {
      if (mounted) {
        setState(() {
          _applications = List<Map<String, dynamic>>.from(widget.initialApplications!);
          _isLoading = false;
        });
      }
      return;
    }

    // 2. Otherwise load cached applications from disk for instant 0ms rendering
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString('cached_home_applications');
      if (cachedStr != null && cachedStr.isNotEmpty && mounted) {
        final decoded = jsonDecode(cachedStr);
        if (decoded is List && decoded.isNotEmpty) {
          setState(() {
            _applications = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
            _isLoading = false;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchApplications() async {
    try {
      final list = await ApiService.getMyApplications();
      if (mounted) {
        setState(() {
          _applications = list;
          _isLoading = false;
        });
      }

      // Persist cache and activity timestamp in background without delaying UI render
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_home_applications', jsonEncode(list));
        final user = await ApiService.getUser();
        if (user != null) {
          await prefs.setString(
            'user_${user["id"]}_last_viewed_applications_time',
            DateTime.now().toIso8601String(),
          );
        }
      } catch (_) {}
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _filteredApplications;
    final bgColor = AppTheme.getBackgroundColor(context);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: Icon(Icons.arrow_back_rounded, color: AppTheme.getTextPrimary(context)),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        backgroundColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Applications',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            Text(
              'Adoption Application Tracker',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _fetchApplications,
            icon: Icon(Icons.refresh_rounded, color: AppTheme.getTextSecondary(context), size: 20),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const ApplicationsSkeletonLoader()
          : Column(
              children: [
                // Filter Tabs: All (Active), Pending, Pre-Approved, Archived
                if (_applications.isNotEmpty)
                  Container(
                    width: double.infinity,
                    color: bgColor,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildFilterChip('all', 'All', _countForFilter('all')),
                          const SizedBox(width: 8),
                          _buildFilterChip('pending', 'Pending', _countForFilter('pending')),
                          const SizedBox(width: 8),
                          _buildFilterChip('approved', 'Pre-Approved', _countForFilter('approved')),
                          const SizedBox(width: 8),
                          _buildFilterChip('archived', 'Archived', _countForFilter('archived')),
                        ],
                      ),
                    ),
                  ),

                Expanded(
                  child: _applications.isEmpty
                      ? _buildEmptyState(isTotalEmpty: true)
                      : filteredList.isEmpty
                          ? _buildEmptyState(isTotalEmpty: false)
                          : RefreshIndicator(
                              onRefresh: _fetchApplications,
                              color: AppTheme.primary,
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 16, 16, 105),
                                itemCount: filteredList.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 12),
                                itemBuilder: (context, index) {
                                  return _ApplicationCard(
                                    application: filteredList[index],
                                    onRefresh: _fetchApplications,
                                  );
                                },
                              ),
                            ),
                ),
              ],
            ),
    );
  }

  Widget _buildFilterChip(String key, String label, int count) {
    final isSelected = _selectedFilter == key;
    final isDark = AppTheme.isDark(context);
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primary
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '$label ($count)',
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : AppTheme.getTextSecondary(context),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({required bool isTotalEmpty}) {
    final isDark = AppTheme.isDark(context);
    final archivedCount = _countForFilter('archived');
    final hasArchived = archivedCount > 0;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _selectedFilter == 'archived'
                    ? Icons.archive_outlined
                    : Icons.assignment_outlined,
                size: 26,
                color: AppTheme.getTextSecondary(context),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isTotalEmpty
                  ? 'No applications yet'
                  : _selectedFilter == 'archived'
                      ? 'No archived applications'
                      : 'No active $_selectedFilter applications',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isTotalEmpty
                  ? 'Discover your personalized pet matches and submit an adoption request.'
                  : _selectedFilter == 'archived'
                      ? 'You have no declined or archived applications.'
                      : hasArchived && _selectedFilter == 'all'
                          ? 'All active applications are resolved. You have $archivedCount application(s) transferred to Archive.'
                          : 'You have no applications under $_selectedFilter status.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.getTextSecondary(context),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            if (!isTotalEmpty && hasArchived && _selectedFilter == 'all') ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedFilter = 'archived'),
                icon: const Icon(Icons.archive_outlined, size: 16),
                label: Text(
                  'View Archived ($archivedCount)',
                  style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primary,
                  side: const BorderSide(color: AppTheme.primary),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredApplications {
    List<Map<String, dynamic>> base;
    if (_selectedFilter == 'all') {
      // In the main "All" view, show active applications (rejected/declined are transferred to archive)
      base = _applications.where((app) => !_isArchived(app)).toList();
    } else if (_selectedFilter == 'approved') {
      base = _applications.where((app) {
        if (_isArchived(app)) return false;
        final status = (app['status'] as String? ?? '').toLowerCase();
        return status == 'approved' || status == 'adopted';
      }).toList();
    } else if (_selectedFilter == 'pending') {
      base = _applications.where((app) {
        if (_isArchived(app)) return false;
        final status = (app['status'] as String? ?? '').toLowerCase();
        return status == 'pending' || status == 'under_review';
      }).toList();
    } else if (_selectedFilter == 'archived') {
      // Archived tab holds all rejected, declined, and archived applications
      base = _applications.where((app) => _isArchived(app)).toList();
    } else {
      base = _applications.where((app) => !_isArchived(app)).toList();
    }

    return _sortApplications(base);
  }

  int _countForFilter(String filter) {
    if (filter == 'all') {
      return _applications.where((app) => !_isArchived(app)).length;
    }
    if (filter == 'approved') {
      return _applications.where((app) {
        if (_isArchived(app)) return false;
        final status = (app['status'] as String? ?? '').toLowerCase();
        return status == 'approved' || status == 'adopted';
      }).length;
    }
    if (filter == 'pending') {
      return _applications.where((app) {
        if (_isArchived(app)) return false;
        final status = (app['status'] as String? ?? '').toLowerCase();
        return status == 'pending' || status == 'under_review';
      }).length;
    }
    if (filter == 'archived') {
      return _applications.where((app) => _isArchived(app)).length;
    }
    return 0;
  }
}

class _ApplicationCard extends StatelessWidget {
  final Map<String, dynamic> application;
  final VoidCallback onRefresh;

  const _ApplicationCard({
    required this.application,
    required this.onRefresh,
  });

  static String _formatMatchPercentage(dynamic raw) {
    if (raw == null) return '';
    final d = raw is num ? raw.toDouble() : (double.tryParse(raw.toString().replaceAll('%', '').trim()) ?? 0.0);
    return d.truncateToDouble() == d ? '${d.toInt()}%' : '${d.toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final status = (application['status'] as String? ?? 'pending').toLowerCase();
    final isAdoptedByOther = application['isAdoptedByOther'] as bool? ?? false;
    final isArchivedDueToAdoption = application['is_archived_due_to_adoption'] == true;
    final scheduledAt = application['scheduledAt'] as String?;
    final eventLocation = application['eventLocation'] as String?;
    final eventNotes = application['eventNotes'] as String?;
    final rejectionReason = (application['rejection_reason'] ?? application['rejectionReason'])?.toString();
    final returnReason = (application['return_reason'] ?? application['returnReason'])?.toString();

    final isScheduled = scheduledAt != null && scheduledAt.isNotEmpty;
    final isSigned = application['is_signed'] == true ||
        (application['signature_url'] != null && application['signature_url'].toString().isNotEmpty);
    final isContractUnlocked = application['contract_unlocked'] == true ||
        application['contractUnlocked'] == true ||
        application['is_finalized'] == true;
    final signedAt = application['signed_at']?.toString();
    final signatureUrl = application['signature_url']?.toString();

    final shelterId = application['shelterPetId'] ?? application['pet_id'] ?? application['petId'] ?? application['pet']?['id'];
    final shelterCode = application['shelterPetCode']?.toString() ?? (shelterId != null ? 'Pet no. $shelterId' : 'Pet');

    String adoptedName = (application['adoptedPetName'] ?? application['proposedName'] ?? application['petName'])?.toString() ?? shelterCode;
    final petBreed = (application['petBreed'] ?? '').toString().trim();
    if (adoptedName.isEmpty ||
        adoptedName.toLowerCase() == 'adopted pet' ||
        (petBreed.isNotEmpty && adoptedName.toLowerCase() == petBreed.toLowerCase())) {
      final proposed = application['proposedName']?.toString();
      adoptedName = (proposed != null && proposed.isNotEmpty && proposed.toLowerCase() != 'adopted pet')
          ? proposed
          : shelterCode;
    }

    final hasCustomName = adoptedName.isNotEmpty &&
        adoptedName.toLowerCase() != 'adopted pet' &&
        adoptedName.toLowerCase() != 'rescued pet' &&
        !adoptedName.toLowerCase().startsWith('pet no.') &&
        adoptedName.toLowerCase() != shelterCode.toLowerCase();

    final petType = (application['petType'] ?? '').toString().trim();
    final breedSpecies = [petBreed, petType]
        .where((s) => s.isNotEmpty && s.toLowerCase() != 'n/a')
        .join(' • ');

    final subtitleText = hasCustomName ? shelterCode : (breedSpecies.isNotEmpty ? breedSpecies : shelterCode);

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
                  color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Pet Image, Info, and Status Badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    ApiService.normalizeImageUrl(application['petImage'] as String?),
                    width: 58,
                    height: 58,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 58,
                      height: 58,
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                      child: Center(
                        child: Icon(Icons.pets_rounded, color: AppTheme.getTextSecondary(context), size: 22),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    adoptedName,
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.getTextPrimary(context),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _buildStatusBadge(
                            status,
                            isScheduled,
                            isAdoptedByOther,
                            isArchivedDueToAdoption: isArchivedDueToAdoption,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              subtitleText,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.getTextSecondary(context),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if ((application['application_source'] ?? application['applicationSource']) == 'recommendation' ||
                              application['compatibility_score'] != null ||
                              application['compatibilityScore'] != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: isDark ? const Color(0xFF059669) : const Color(0xFFA7F3D0)),
                              ),
                              child: Text(
                                (application['compatibility_score'] ?? application['compatibilityScore']) != null
                                    ? 'Quiz Match ${_formatMatchPercentage(application['compatibility_score'] ?? application['compatibilityScore'])}'
                                    : 'Quiz Match',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Applied: ${application['dateApplied'] ?? 'Recently'}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.getTextSecondary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Adoption Application Tracker Stepper & Milestone Banner
            _buildTrackerSection(
              context,
              status: status,
              isAdoptedByOther: isAdoptedByOther,
              isScheduled: isScheduled,
              scheduledAt: scheduledAt,
              isSigned: isSigned,
              isContractUnlocked: isContractUnlocked,
              rejectionReason: rejectionReason,
              returnReason: returnReason,
            ),

            // Scheduled Pickup Info (if approved and scheduled)
            if (status == 'approved' && isScheduled) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark ? AppTheme.darkCardBorder : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.event_available_rounded, size: 14, color: AppTheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Pickup: $scheduledAt',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppTheme.darkTextPrimary : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (eventLocation != null && eventLocation.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: isDark ? AppTheme.darkTextSecondary : const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              eventLocation,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: isDark ? AppTheme.darkTextSecondary : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (eventNotes != null && eventNotes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        eventNotes,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: isDark ? AppTheme.darkTextSecondary : const Color(0xFF64748B),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            // Action Row / States
            if (status == 'approved' && !isSigned) ...[
              // Action: Contract Signing Required
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (_) => SignContractDialog(
                        application: application,
                        onSigned: onRefresh,
                      ),
                    );
                  },
                  icon: const Icon(Icons.draw_rounded, size: 16, color: Colors.white),
                  label: Text(
                    'Pre-Sign Adoption Agreement',
                    style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Center(
                child: Text(
                  'Pre-signing saves time. Original documents must still be presented on-site.',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                  ),
                ),
              ),
            ] else if ((status == 'approved' || status == 'adopted') && isSigned) ...[
              // State: Signed & Health Hub Access
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children:
                  [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          isContractUnlocked ? Icons.verified_rounded : Icons.schedule_rounded,
                          size: 14,
                          color: isContractUnlocked ? const Color(0xFF059669) : const Color(0xFFD97706),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            isContractUnlocked
                                ? (signedAt != null && signedAt.isNotEmpty
                                    ? 'Handover Finalized - Contract Unlocked ($signedAt)'
                                    : 'Handover Finalized - Contract Unlocked')
                                : 'Agreement Pre-Signed - Awaiting On-Site Handover',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isContractUnlocked ? const Color(0xFF059669) : const Color(0xFFD97706),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (signatureUrl != null && signatureUrl.isNotEmpty)
                    GestureDetector(
                      onTap: () => _showSignatureDialog(context, signatureUrl),
                      child: Text(
                        'View Pre-Signature',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                ],
              ),
              if (!isContractUnlocked) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF78350F).withValues(alpha: 0.25) : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? const Color(0xFFD97706).withValues(alpha: 0.35) : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 14,
                        color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final bool isStudent = (application['employment_status']?.toString().toLowerCase() == 'student') ||
                                 (application['employmentStatus']?.toString().toLowerCase() == 'student') ||
                                application['is_student'] == true ||
                                application['isStudent'] == true ||
                                (application['id_type']?.toString().toLowerCase().contains('student') ?? false) ||
                                (application['id_type']?.toString().toLowerCase().contains('cor') ?? false);
                            final String idDocName = isStudent ? 'Student ID/COR' : 'Valid ID';
                            final bool isRented = (application['home_ownership'] == 'rented' || application['homeOwnership'] == 'rented');
                            return Text(
                              isRented
                                  ? 'Note: You have pre-signed the Adoption Agreement. Please bring the original copies of your uploaded $idDocName and Proof of Residence (Barangay Certificate, Lease Contract, or Landlord Permission Letter) on your scheduled date. The Pet Health Hub and official contract will unlock after CAWS staff physically verifies your documents and completes the pet handover.'
                                  : 'Note: You have pre-signed the Adoption Agreement. Please bring the original copies of your uploaded $idDocName and Barangay Certificate on your scheduled date. The Pet Health Hub and official contract will unlock after CAWS staff physically verifies your identification and completes the pet handover.',
                              style: GoogleFonts.poppins(
                                fontSize: 10.5,
                                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                                height: 1.35,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isContractUnlocked) ...[
                Builder(builder: (context) {
                  final kStatus = (application['kapon_status'] ?? '').toString().toLowerCase().trim();
                  if (kStatus == 'scheduled') {
                    final kDate = application['kapon_scheduled_date']?.toString() ?? 'Scheduled';
                    final kVenue = (application['kapon_venue'] ?? '').toString().trim();
                    final kInstructions = (application['kapon_instructions'] ?? '').toString().trim();
                    final Color kTextColor = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1);
                    final Color kIconColor = isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);
                    return Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF082F49).withValues(alpha: 0.3) : const Color(0xFFF0F9FF),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: isDark ? const Color(0xFF0284C7).withValues(alpha: 0.35) : const Color(0xFFBAE6FD)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.event_available_rounded, size: 14, color: kIconColor),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Kapon Scheduled: $kDate',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: kTextColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (kVenue.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.location_on_rounded, size: 13, color: kIconColor),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Where: $kVenue',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: kTextColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (kInstructions.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.info_outline_rounded, size: 13, color: kIconColor),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Instructions: $kInstructions',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: isDark ? const Color(0xFFBAE6FD) : const Color(0xFF0C4A6E),
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  } else if (kStatus == 'awaiting_schedule') {
                    return Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF78350F).withValues(alpha: 0.2) : const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: isDark ? const Color(0xFFD97706).withValues(alpha: 0.3) : const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.schedule_rounded, size: 14, color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Kapon Queue: Awaiting shelter schedule announcement',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
              ],
              const SizedBox(height: 8),
              // When not finalized: Pet Health Hub is locked and cannot be clicked
              Builder(builder: (context) {
                if (!isContractUnlocked) {
                  return SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.lock_outline_rounded, size: 15, color: Color(0xFF94A3B8)),
                      label: Text(
                        'Pet Health Card (Locked until Handover)',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF94A3B8),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        disabledForegroundColor: const Color(0xFF94A3B8),
                      ),
                    ),
                  );
                }

                // Show 'Name Your Pet' if pet has no custom name, otherwise show Health Hub
                final hasCustomName = adoptedName.isNotEmpty &&
                    adoptedName.toLowerCase() != 'adopted pet' &&
                    adoptedName.toLowerCase() != 'rescued pet' &&
                    !adoptedName.toLowerCase().startsWith('pet no.') &&
                    adoptedName.toLowerCase() != shelterCode.toLowerCase();

                final contractId = (application['id'] as num?)?.toInt() ?? 0;

                if (!hasCustomName) {
                  return Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _showEditNameDialog(context, application, adoptedName, onRefresh),
                          icon: const Icon(Icons.drive_file_rename_outline_rounded, size: 15, color: Colors.white),
                          label: Text(
                            'Name Your Adopted Pet First',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF199CA4),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      if (contractId > 0) ...[
                        const SizedBox(height: 8),
                        DownloadContractButton(applicationId: contractId),
                      ],
                    ],
                  );
                }

                return Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdoptedPetHubScreen(application: application),
                            ),
                          ).then((_) => onRefresh());
                        },
                        icon: const Icon(Icons.medical_services_outlined, size: 15, color: AppTheme.primary),
                        label: Text(
                          'View Pet Health Card History',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    if (contractId > 0) ...[
                      const SizedBox(height: 8),
                      DownloadContractButton(applicationId: contractId),
                    ],
                  ],
                );
              }),
            ] else if (status == 'rejected' && rejectionReason != null && rejectionReason.isNotEmpty) ...[
              // State: Declined Note
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFEE2E2)),
                ),
                child: Text(
                  'Note: $rejectionReason',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: const Color(0xFF991B1B),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showEditNameDialog(
    BuildContext context,
    Map<String, dynamic> application,
    String currentName,
    VoidCallback onRefresh,
  ) {
    final petId = (application['shelterPetId'] ?? application['pet_id'] ?? application['petId'] ?? application['pet']?['id']) as int?;
    if (petId == null) return;

    final isDefault = currentName.toLowerCase() == 'adopted pet' ||
        currentName.toLowerCase() == 'rescued pet' ||
        currentName.toLowerCase().startsWith('pet no.');
    final controller = TextEditingController(text: isDefault ? '' : currentName);
    bool isSaving = false;
    final isDark = AppTheme.isDark(context);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: isDark ? const BorderSide(color: AppTheme.darkCardBorder, width: 0.8) : BorderSide.none,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: isDark ? 0.2 : 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.drive_file_rename_outline_rounded,
                            color: AppTheme.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isDefault ? 'Name Your Adopted Pet' : 'Change Pet Name',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppTheme.darkTextPrimary : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isDefault
                          ? 'Enter your decided name for this pet. This name will appear on your health records and shelter documents.'
                          : 'You may rename this pet or leave the field empty to keep the current name.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: isDark ? AppTheme.darkTextSecondary : const Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: isDark ? AppTheme.darkTextPrimary : const Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: 'e.g. Bella, Milo, Rocky',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 13,
                          color: isDark ? AppTheme.darkTextSecondary : Colors.grey.shade400,
                        ),
                        prefixIcon: const Icon(Icons.pets_rounded, size: 18, color: AppTheme.primary),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: isDark ? AppTheme.darkCardBorder : const Color(0xFFE2E8F0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: isDark ? AppTheme.darkCardBorder : const Color(0xFFE2E8F0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppTheme.primary, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isSaving ? null : () => Navigator.pop(dialogContext),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
                              foregroundColor: isDark ? Colors.white : const Color(0xFF475569),
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            child: Text(
                              'Cancel',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white : const Color(0xFF475569),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isSaving
                                ? null
                                : () async {
                                    final entered = controller.text.trim();
                                    // If the pet already has a real name and the field is empty,
                                    // the user chose not to rename — just close the dialog.
                                    if (entered.isEmpty) {
                                      if (!isDefault) Navigator.pop(dialogContext);
                                      return;
                                    }
                                    setDialogState(() => isSaving = true);
                                    try {
                                      await ApiService.updatePetName(
                                        petId: petId,
                                        name: entered,
                                      );
                                      if (context.mounted) {
                                        Navigator.pop(dialogContext);
                                        onRefresh();
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Pet name updated to "$entered"',
                                              style: GoogleFonts.poppins(fontSize: 13),
                                            ),
                                            backgroundColor: AppTheme.successColor,
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      setDialogState(() => isSaving = false);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              e.toString().replaceAll('Exception: ', ''),
                                              style: GoogleFonts.poppins(fontSize: 13),
                                            ),
                                            backgroundColor: const Color(0xFFDC2626),
                                            behavior: SnackBarBehavior.floating,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                          ),
                                        );
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            child: isSaving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : Text(
                                    'Save Name',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatusBadge(
    String status,
    bool isScheduled,
    bool isAdoptedByOther, {
    bool isArchivedDueToAdoption = false,
  }) {
    Color dotColor;
    Color bgColor;
    String label;

    if (isAdoptedByOther || isArchivedDueToAdoption) {
      label = isAdoptedByOther ? 'Adopted by Other' : 'Archived';
      dotColor = const Color(0xFF64748B);
      bgColor = const Color(0xFFF1F5F9);
    } else if (isScheduled && status != 'approved' && status != 'rejected') {
      label = 'Scheduled';
      dotColor = const Color(0xFF9333EA);
      bgColor = const Color(0xFFF3E8FF);
    } else {
      switch (status) {
        case 'approved':
          label = 'Pre-Approved';
          dotColor = const Color(0xFF9333EA);
          bgColor = const Color(0xFFF3E8FF);
          break;
        case 'rejected':
          label = 'Declined';
          dotColor = const Color(0xFFDC2626);
          bgColor = const Color(0xFFFEF2F2);
          break;
        case 'returned':
          label = 'Returned';
          dotColor = const Color(0xFFEA580C);
          bgColor = const Color(0xFFFFF7ED);
          break;
        case 'under_review':
          label = 'Reviewing';
          dotColor = const Color(0xFF2563EB);
          bgColor = const Color(0xFFEFF6FF);
          break;
        default:
          label = 'Pending';
          dotColor = const Color(0xFFD97706);
          bgColor = const Color(0xFFFFFBEB);
          break;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: dotColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerSection(
    BuildContext context, {
    required String status,
    required bool isAdoptedByOther,
    required bool isScheduled,
    required String? scheduledAt,
    required bool isSigned,
    required bool isContractUnlocked,
    required String? rejectionReason,
    String? returnReason,
  }) {
    int currentStep = 0; // 0: Submitted, 1: Review, 2: Interview, 3: Finalize
    String statusMessage = 'Application submitted and queued for shelter evaluation.';
    Color statusColor = const Color(0xFFD97706);
    Color statusBg = const Color(0xFFFEF3C7);
    bool isDeclined = false;

    if (status == 'returned') {
      isDeclined = true;
      statusColor = const Color(0xFFEA580C);
      statusBg = const Color(0xFFFFF7ED);
      currentStep = 3;
      statusMessage = returnReason != null && returnReason.isNotEmpty
          ? 'Pet returned to CAWS shelter custody: $returnReason'
          : 'Pet custody was returned to CAWS shelter after inspection.';
    } else if (isAdoptedByOther || status == 'rejected') {
      isDeclined = true;
      statusColor = const Color(0xFFDC2626);
      statusBg = const Color(0xFFFEE2E2);
      currentStep = 1;
      statusMessage = rejectionReason != null && rejectionReason.isNotEmpty
          ? 'Application not approved: $rejectionReason'
          : 'Application was not approved by the shelter coordinators.';
    } else if (status == 'adopted' || (status == 'approved' && isContractUnlocked)) {
      statusColor = AppTheme.primary;
      statusBg = AppTheme.primaryLight;
      currentStep = 3;
      statusMessage = 'Adoption finalized! Companion is officially in your care.';
    } else if (status == 'approved') {
      if (isSigned) {
        statusColor = const Color(0xFF10B981);
        statusBg = const Color(0xFFD1FAE5);
        currentStep = 3;
        statusMessage = 'Agreement pre-signed! Awaiting physical document verification and handover.';
      } else if (isScheduled) {
        statusColor = const Color(0xFF7C3AED);
        statusBg = const Color(0xFFEDE9FE);
        currentStep = 2;
        statusMessage = 'Pickup scheduled for $scheduledAt. Pre-sign the adoption agreement below to save time.';
      } else {
        statusColor = const Color(0xFF10B981);
        statusBg = const Color(0xFFD1FAE5);
        currentStep = 2;
        statusMessage = 'Pre-Approved! Please review and pre-sign the adoption agreement below.';
      }
    } else if (status == 'under_review') {
      statusColor = const Color(0xFF0284C7);
      statusBg = const Color(0xFFE0F2FE);
      currentStep = 1;
      statusMessage = 'Staff is actively reviewing your adoption questionnaire.';
    } else {
      statusColor = const Color(0xFFD97706);
      statusBg = const Color(0xFFFEF3C7);
      currentStep = 0;
      statusMessage = 'Application submitted and queued for shelter evaluation.';
    }

    final isDark = AppTheme.isDark(context);

    return Container(
      margin: const EdgeInsets.only(top: 14, bottom: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getCardBorder(context), width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'ADOPTION PROGRESS',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.getTextSecondary(context),
                  letterSpacing: 0.6,
                ),
              ),
              Text(
                status == 'returned'
                    ? 'Returned'
                    : isDeclined
                        ? 'Declined'
                        : isContractUnlocked
                            ? 'Finalized'
                            : 'Step ${currentStep + 1} of 4',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildTrackerStepper(context, currentStep, isDeclined: isDeclined),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: statusBg.withValues(alpha: isDark ? 0.25 : 0.65),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: statusColor.withValues(alpha: 0.3), width: 0.8),
            ),
            child: Row(
              children: [
                Icon(
                  isDeclined
                      ? Icons.info_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 14,
                  color: statusColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    statusMessage,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackerStepper(BuildContext context, int currentStep, {bool isDeclined = false}) {
    final steps = ['Submitted', 'Review', 'Interview', 'Finalize'];
    final isDark = AppTheme.isDark(context);

    return Row(
      children: List.generate(steps.length * 2 - 1, (index) {
        if (index.isOdd) {
          final stepBefore = index ~/ 2;
          final isCompleted = !isDeclined && stepBefore < currentStep;
          return Expanded(
            child: Container(
              height: 2.5,
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppTheme.primary
                    : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }

        final stepIndex = index ~/ 2;
        final isCompleted = !isDeclined && stepIndex < currentStep;
        final isCurrent = !isDeclined && stepIndex == currentStep;
        final isStepDeclined = isDeclined && stepIndex == currentStep;

        final Color circleColor = isStepDeclined
            ? const Color(0xFFDC2626)
            : isCompleted || isCurrent
                ? AppTheme.primary
                : (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1));

        final Color circleBg = isStepDeclined
            ? (isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2))
            : isCompleted
                ? AppTheme.primary
                : isCurrent
                    ? AppTheme.primary.withValues(alpha: 0.15)
                    : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9));

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: circleBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: circleColor,
                  width: isCurrent ? 2 : 1.5,
                ),
                boxShadow: isCurrent
                    ? [
                        BoxShadow(
                          color: AppTheme.primary.withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: isCompleted
                    ? const Icon(Icons.check, size: 12, color: Colors.white)
                    : isStepDeclined
                        ? const Icon(Icons.close, size: 12, color: Color(0xFFDC2626))
                        : Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: circleColor,
                              shape: BoxShape.circle,
                            ),
                          ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              steps[stepIndex],
              style: GoogleFonts.poppins(
                fontSize: 9.5,
                fontWeight: isCurrent || isCompleted ? FontWeight.w700 : FontWeight.w500,
                color: isCurrent ? (isDark ? Colors.white : const Color(0xFF0F172A)) : AppTheme.getTextSecondary(context),
                letterSpacing: -0.2,
              ),
            ),
          ],
        );
      }),
    );
  }

  void _showSignatureDialog(BuildContext context, String signatureUrl) {
    final isDark = AppTheme.isDark(context);
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: isDark ? const BorderSide(color: AppTheme.darkCardBorder, width: 0.8) : BorderSide.none,
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Adopter Digital Signature',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppTheme.darkTextPrimary : const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                height: 120,
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? AppTheme.darkCardBorder : const Color(0xFFE2E8F0),
                  ),
                ),
                child: isDark
                    ? ColorFiltered(
                        colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                        child: Image.network(
                          ApiService.normalizeImageUrl(signatureUrl),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Center(
                            child: Text('Signature on file', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ),
                        ),
                      )
                    : Image.network(
                        ApiService.normalizeImageUrl(signatureUrl),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Center(
                          child: Text('Signature on file', style: TextStyle(fontSize: 12, color: Colors.grey)),
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
