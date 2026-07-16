import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:photo_view/photo_view.dart';
import 'package:image_picker/image_picker.dart';
import '../../../services/gallery_service.dart';

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late GalleryService _galleryService;
  bool _isUploading = false;
  String _selectedCategory = 'all';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _galleryService = GalleryService();
    
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          if (_tabController.index == 0) _selectedCategory = 'all';
          else if (_tabController.index == 1) _selectedCategory = 'food';
          else if (_tabController.index == 2) _selectedCategory = 'body';
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // Method to refresh gallery
  void _refreshGallery() {
    setState(() {});
  }

  void _viewImage(Map<String, dynamic> image) {
    final imageUrl = image['imageUrl'] ?? '';
    final title = image['title'] ?? 'Image';
    final category = image['category'] ?? 'general';
    final aiDataRaw = image['aiData'];
    final description = image['description'] ?? '';

    // Convert aiData to Map<String, dynamic> safely
    Map<String, dynamic> aiData = {};
    if (aiDataRaw != null && aiDataRaw is Map) {
      aiData = Map<String, dynamic>.from(aiDataRaw);
    }

    if (imageUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error loading image'), backgroundColor: Colors.red),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (BuildContext context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            title: Text(title, style: const TextStyle(color: Colors.white)),
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.5,
                  child: PhotoView(
                    imageProvider: NetworkImage(_galleryService.getFullQualityImageUrl(imageUrl)),
                    backgroundDecoration: const BoxDecoration(color: Colors.black),
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 2,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: category == 'food' 
                              ? const Color(0xFFFF6600).withOpacity(0.2)
                              : const Color(0xFF00F0FF).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          category == 'food' ? '🍔 Food Analysis' : '💪 Body Analysis',
                          style: TextStyle(
                            fontSize: 12,
                            color: category == 'food' 
                                ? const Color(0xFFFF6600)
                                : const Color(0xFF00F0FF),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (aiData.isNotEmpty) ...[
                        if (category == 'food') 
                          _buildFoodAnalysis(aiData)
                        else 
                          _buildBodyAnalysis(aiData),
                      ] else if (description.isNotEmpty) ...[
                        _buildDescriptionSection(description),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(Icons.access_time, size: 14, color: Colors.white38),
                          const SizedBox(width: 4),
                          Text(
                            _formatDate(image['createdAt']),
                            style: const TextStyle(fontSize: 12, color: Colors.white38),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: () => _showDeleteDialog(context, image['id'], title),
                          icon: const Icon(Icons.delete_outline, color: Colors.red),
                          label: const Text('Delete Image', style: TextStyle(color: Colors.red)),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showDeleteDialog(BuildContext parentContext, String imageId, String imageTitle) {
    showDialog(
      context: parentContext,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Image', style: TextStyle(color: Colors.white)),
        content: Text('Delete "$imageTitle"?', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () async {
              // Close dialog first
              Navigator.pop(dialogContext);
              
              // Show deleting indicator
              ScaffoldMessenger.of(parentContext).showSnackBar(
                const SnackBar(content: Text('Deleting...'), backgroundColor: Colors.orange),
              );
              
              // Delete the image
              final success = await _galleryService.deleteImage(imageId);
              
              if (success && mounted) {
                // Close the image detail screen
                Navigator.pop(parentContext);
                
                // Refresh the gallery
                _refreshGallery();
                
                // Show success message
                ScaffoldMessenger.of(parentContext).showSnackBar(
                  const SnackBar(content: Text('🗑️ Image deleted successfully'), backgroundColor: Colors.green),
                );
              } else if (mounted) {
                ScaffoldMessenger.of(parentContext).showSnackBar(
                  const SnackBar(content: Text('Delete failed'), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodAnalysis(Map<String, dynamic> aiData) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFF6600).withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.analytics, color: Color(0xFFFF6600), size: 20),
              SizedBox(width: 8),
              Text(
                'NUTRITION FACTS',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildNutrientRow('Calories', '${aiData['calories'] ?? 0}', 'kcal', const Color(0xFFFF6600)),
          const SizedBox(height: 8),
          _buildNutrientRow('Protein', '${aiData['protein'] ?? 0}', 'g', const Color(0xFF00F0FF)),
          const SizedBox(height: 8),
          _buildNutrientRow('Carbs', '${aiData['carbs'] ?? 0}', 'g', const Color(0xFF00FF66)),
          const SizedBox(height: 8),
          _buildNutrientRow('Fat', '${aiData['fat'] ?? 0}', 'g', const Color(0xFFFF006E)),
          if (aiData['fiber'] != null && aiData['fiber'] > 0) ...[
            const SizedBox(height: 8),
            _buildNutrientRow('Fiber', '${aiData['fiber']}', 'g', const Color(0xFF9C27B0)),
          ],
          if (aiData['servingSize'] != null && aiData['servingSize'].toString().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.restaurant, size: 14, color: Colors.white54),
                  const SizedBox(width: 8),
                  Text(
                    'Serving Size: ${aiData['servingSize']}',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBodyAnalysis(Map<String, dynamic> aiData) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF00F0FF).withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.accessibility_new, color: Color(0xFF00F0FF), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'BODY ANALYSIS',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildNutrientRow('Body Type', aiData['bodyType'] ?? 'N/A', '', const Color(0xFFFF6600)),
              const SizedBox(height: 8),
              _buildNutrientRow('Body Fat', '${(aiData['bodyFatPercent'] as num?)?.round() ?? 0}', '%', const Color(0xFF00F0FF)),
              const SizedBox(height: 8),
              _buildNutrientRow('Muscle Mass', aiData['muscleMass'] ?? 'N/A', '', const Color(0xFF00FF66)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF00FF66).withOpacity(0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.psychology, color: Color(0xFF00FF66), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'AI ANALYSIS',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                aiData['analysis'] ?? 'No analysis available',
                style: const TextStyle(fontSize: 14, color: Colors.white70, height: 1.5),
              ),
            ],
          ),
        ),
        if (aiData['recommendations'] != null && (aiData['recommendations'] as List).isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFF6600).withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.lightbulb, color: Color(0xFFFF6600), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'RECOMMENDATIONS',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...(aiData['recommendations'] as List).asMap().entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${entry.key + 1}.', style: const TextStyle(color: Color(0xFFFF6600), fontWeight: FontWeight.bold)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(entry.value, style: const TextStyle(fontSize: 13, color: Colors.white70))),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNutrientRow(String label, String value, String unit, Color color) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.white70)),
        const Spacer(),
        Text(
          '$value $unit',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildDescriptionSection(String description) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DESCRIPTION',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white54,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(fontSize: 14, color: Colors.white70, height: 1.5),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Gallery',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: Colors.black,
        elevation: 0,
        // actions: []  // 👈 REMOVED - No add photo button
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFFFF6600),
          unselectedLabelColor: Colors.white54,
          indicatorColor: const Color(0xFFFF6600),
          tabs: const [
            Tab(text: 'All', icon: Icon(Icons.grid_view_rounded)),
            Tab(text: 'Food', icon: Icon(Icons.restaurant)),
            Tab(text: 'Progress', icon: Icon(Icons.fitness_center)),
          ],
        ),
      ),
      body: _isUploading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFFFF6600)),
                  SizedBox(height: 16),
                  Text('Uploading...', style: TextStyle(color: Colors.white70)),
                ],
              ),
            )
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: _galleryService.getImages(
                category: _selectedCategory == 'all' ? null : _selectedCategory,
              ),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.white54)),
                  );
                }

                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFFFF6600)),
                  );
                }

                final images = snapshot.data!;
                
                if (images.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.photo_library, size: 64, color: Colors.white.withOpacity(0.2)),
                        const SizedBox(height: 16),
                        Text(
                          _selectedCategory == 'all' 
                              ? 'No images yet' 
                              : 'No ${_selectedCategory} images',
                          style: const TextStyle(color: Colors.white54, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Images will appear here when added',
                          style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 13),
                        ),
                      ],
                    ),
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: images.length,
                  itemBuilder: (context, index) {
                    final image = images[index];
                    return GestureDetector(
                      onTap: () => _viewImage(image),
                      onLongPress: () => _showDeleteDialog(context, image['id'], image['title']),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: Colors.white.withOpacity(0.05),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                                child: CachedNetworkImage(
                                  imageUrl: _galleryService.getOptimizedImageUrl(image['imageUrl']),
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                  placeholder: (context, url) => Container(
                                    color: Colors.white.withOpacity(0.05),
                                    child: const Center(
                                      child: CircularProgressIndicator(color: Color(0xFFFF6600), strokeWidth: 2),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) => Container(
                                    color: Colors.white.withOpacity(0.05),
                                    child: const Icon(Icons.broken_image, color: Colors.white38),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: image['category'] == 'food' 
                                              ? const Color(0xFFFF6600).withOpacity(0.2)
                                              : const Color(0xFF00F0FF).withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          image['category'] == 'food' ? '🍔 Food' : '💪 Progress',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: image['category'] == 'food' 
                                                ? const Color(0xFFFF6600)
                                                : const Color(0xFF00F0FF),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        _formatDate(image['createdAt']),
                                        style: const TextStyle(fontSize: 10, color: Colors.white38),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    image['title'],
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    
    if (diff.inDays == 0) return 'Today';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}