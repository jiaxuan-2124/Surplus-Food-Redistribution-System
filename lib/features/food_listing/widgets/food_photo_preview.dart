import 'package:flutter/material.dart';

/// Shows the whole photo (no cropping). Tap it to view full screen and zoom.
class FoodPhotoPreview extends StatelessWidget {
  final ImageProvider image;
  const FoodPhotoPreview({super.key, required this.image});

  Widget _error(BuildContext context, Object error, StackTrace? stack) =>
      const Center(child: Text('Could not load photo'));

  void _openFullScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
              backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: SizedBox.expand(
            child: InteractiveViewer(
              maxScale: 4,
              child: Image(
                  image: image, fit: BoxFit.contain, errorBuilder: _error),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openFullScreen(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 260,
          width: double.infinity,
          color: const Color(0xFFF3F4F6),
          child: Stack(fit: StackFit.expand, children: [
            Image(image: image, fit: BoxFit.contain, errorBuilder: _error),
            const Positioned(
              right: 8,
              bottom: 8,
              child: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.black54,
                child: Icon(Icons.zoom_in, size: 18, color: Colors.white),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}