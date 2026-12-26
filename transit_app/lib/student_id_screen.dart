import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

class StudentIdScreen extends StatefulWidget {
  final String deviceId;
  const StudentIdScreen({super.key, required this.deviceId});

  @override
  State<StudentIdScreen> createState() => _StudentIdScreenState();
}

class _StudentIdScreenState extends State<StudentIdScreen> {
  static const String _backendUrl = 'https://busam.onrender.com';

  // BUSAM theme
  static const Color _primaryColor = Color(0xFF17172F);
  static const Color _backgroundColor = Color(0xFFF8F8FA);
  static const Color _fieldColor = Color(0xFFF3F3F5);
  static const Color _textColor = Color(0xFF17172F);
  static const Color _secondaryText = Color(0xFF777782);

  File? _selectedImage;
  Uint8List? _remoteImageBytes;
  bool _loading = false;
  String? _status;
  String? _expiryDate;

  @override
  void initState() {
    super.initState();
    _fetchStatus();
  }

  Future<void> _fetchStatus() async {
    try {
      final response = await http.get(
        Uri.parse('$_backendUrl/student-id/status/${widget.deviceId}'),
      );
      final data = jsonDecode(response.body);

      Uint8List? bytes;
      final imageBase64 = data['image_base64'] as String?;
      if (imageBase64 != null && imageBase64.isNotEmpty) {
        bytes = base64Decode(imageBase64);
      }

      setState(() {
        _status = data['status'];
        _expiryDate = data['expiry_date'];
        if (bytes != null) _remoteImageBytes = bytes;
      });
    } catch (e) {
      // silently ignore
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 70);
    if (picked != null) {
      setState(() => _selectedImage = File(picked.path));
    }
  }

  Future<void> _submitId() async {
    if (_selectedImage == null) return;

    setState(() => _loading = true);

    try {
      final bytes = await _selectedImage!.readAsBytes();
      final base64Image = base64Encode(bytes);

      final response = await http.post(
        Uri.parse('$_backendUrl/student-id/submit'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'device_id': widget.deviceId,
          'image_base64': base64Image,
        }),
      );
      final data = jsonDecode(response.body);

      setState(() {
        _loading = false;
        if (data['success'] == true) {
          _status = 'pending';
          // Keep the picked image as the on-screen preview until the
          // backend status check returns the stored copy.
          _remoteImageBytes = bytes;
          _selectedImage = null;
        }
      });

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(data['message'] ?? 'Submitted')));
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ----------------------------------------------------------
  // STATUS BADGE
  // ----------------------------------------------------------

  Widget _statusBadge() {
    late IconData icon;
    late Color color;
    late String label;

    switch (_status) {
      case 'approved':
        icon = Icons.check_circle;
        color = Colors.green;
        label = _expiryDate != null ? 'Valid until $_expiryDate' : 'Verified';
        break;
      case 'pending':
        icon = Icons.hourglass_top_rounded;
        color = Colors.orange;
        label = 'Pending review';
        break;
      case 'rejected':
        icon = Icons.error_outline;
        color = Colors.redAccent;
        label = 'Rejected — please resubmit';
        break;
      default:
        return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // ID IMAGE CARD
  // ----------------------------------------------------------

  Widget _idImageCard() {
    Widget imageWidget;

    if (_remoteImageBytes != null) {
      imageWidget = Image.memory(
        _remoteImageBytes!,
        width: double.infinity,
        height: 220,
        fit: BoxFit.cover,
      );
    } else if (_selectedImage != null) {
      imageWidget = Image.file(
        _selectedImage!,
        width: double.infinity,
        height: 220,
        fit: BoxFit.cover,
      );
    } else {
      imageWidget = Container(
        width: double.infinity,
        height: 220,
        color: _fieldColor,
        child: const Center(
          child: Icon(Icons.badge_outlined, size: 56, color: _secondaryText),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: imageWidget,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasSubmission =
        _status == 'approved' ||
        _status == 'pending' ||
        (_status == 'rejected' && _remoteImageBytes != null);

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _backgroundColor,
        elevation: 0,
        foregroundColor: _textColor,
        title: const Text(
          'Student ID',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The ID image is the main thing on screen — status is just
              // a small badge, not a full-page takeover.
              _idImageCard(),

              const SizedBox(height: 16),

              if (_status != null) Center(child: _statusBadge()),

              if (_status == 'rejected') ...[
                const SizedBox(height: 16),
                const Text(
                  'Your previous submission was rejected. Upload a new photo to try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _secondaryText, fontSize: 13),
                ),
              ],

              if (_status != 'approved' && _status != 'pending') ...[
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.camera_alt, size: 18),
                        label: const Text('Camera'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textColor,
                          side: const BorderSide(
                            color: _fieldColor,
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _pickImage(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.photo_library, size: 18),
                        label: const Text('Gallery'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textColor,
                          side: const BorderSide(
                            color: _fieldColor,
                            width: 1.5,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => _pickImage(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: (_selectedImage == null || _loading)
                        ? null
                        : _submitId,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: _primaryColor.withOpacity(0.4),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Submit for verification',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ],

              if (!hasSubmission && _status != 'rejected') ...[
                const SizedBox(height: 12),
                const Text(
                  'Take or upload a clear photo of your student ID.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _secondaryText, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
