import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_petadopt/services/api_service.dart';
import 'package:mobile_petadopt/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class DownloadContractButton extends StatefulWidget {
  final int applicationId;

  const DownloadContractButton({
    super.key,
    required this.applicationId,
  });

  @override
  State<DownloadContractButton> createState() => _DownloadContractButtonState();
}

class _DownloadContractButtonState extends State<DownloadContractButton> {
  bool _isDownloading = false;

  Future<void> _downloadContract() async {
    if (_isDownloading || widget.applicationId <= 0) return;
    setState(() => _isDownloading = true);

    try {
      final url = await ApiService.getContractDownloadUrl(widget.applicationId);
      if (url == null || url.isEmpty) {
        throw Exception('Unable to generate adoption contract link right now.');
      }

      final uri = Uri.parse(url);
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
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
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _isDownloading ? null : _downloadContract,
        icon: _isDownloading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.primary,
                ),
              )
            : const Icon(
                Icons.download_rounded,
                size: 16,
                color: AppTheme.primary,
              ),
        label: Text(
          _isDownloading ? 'Preparing Contract...' : 'Download Adoption Contract',
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppTheme.primary,
          ),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 9),
          side: BorderSide(
            color: isDark
                ? AppTheme.primary.withValues(alpha: 0.45)
                : AppTheme.primary.withValues(alpha: 0.35),
          ),
          backgroundColor: isDark
              ? AppTheme.primary.withValues(alpha: 0.08)
              : AppTheme.primary.withValues(alpha: 0.04),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}
